import 'dart:math' as math;

import 'controls_rules.dart';
import 'project_plan.dart';
import 'project_rules.dart';

enum RescueKind { keep, capacity, scope }

typedef RescueOption = ({
  RescueKind kind,
  Map<String, DateTime?> forecasts,
  DateTime? finish,
  double cost,
  String subject,
});

/// The contractor rate the web assumes for added capacity, per hour.
const contractorRate = 7500.0;

/// Three ways to recover the latest milestone, compared in a sandbox.
List<RescueOption> rescueOptions(ProjectDetail p) {
  ({Map<String, DateTime?> forecasts, DateTime? finish}) run(ProjectDetail q) {
    final forecasts = {
      for (final m in q.milestones) m.id: milestoneForecast(q, m),
    };
    final ends = q.tasks.where((t) => t.state != PlanTaskState.cancelled);
    return (
      forecasts: forecasts,
      finish: ends.isEmpty
          ? null
          : ends.map((t) => t.end).reduce((a, b) => a.isAfter(b) ? a : b),
    );
  }

  final keep = run(p);
  final critical = p.tasks
      .where((t) => criticalTasks(p).contains(t.id))
      .fold<PlanTask?>(
        null,
        (a, t) => a == null || t.duration > a.duration ? t : a,
      );
  final faster = critical == null
      ? p
      : p.copyWith(
          tasks: ripple(
            [
              for (final t in p.tasks)
                t.id == critical.id
                    ? PlanTask(
                        id: t.id,
                        title: t.title,
                        deliverable: t.deliverable,
                        owner: t.owner,
                        start: t.start,
                        duration: math.max(1, (t.duration * .7).floor()),
                        state: t.state,
                        effort: t.effort,
                        deps: t.deps,
                      )
                    : t,
            ],
            critical.id,
            0,
          ),
        );
  final dropped = p.deliverables
      .where((d) => d.state != DeliverableState.accepted)
      .lastOrNull;
  final smaller = dropped == null
      ? p
      : p.copyWith(
          tasks: [
            for (final t in p.tasks)
              if (t.deliverable != dropped.id) t,
          ],
        );
  final capacity = run(faster);
  final scope = run(smaller);
  return [
    (
      kind: RescueKind.keep,
      forecasts: keep.forecasts,
      finish: keep.finish,
      cost: 0,
      subject: '',
    ),
    (
      kind: RescueKind.capacity,
      forecasts: capacity.forecasts,
      finish: capacity.finish,
      cost: critical == null
          ? 0
          : (critical.effort ?? critical.duration * 8) * .3 * contractorRate,
      subject: critical?.title ?? '',
    ),
    (
      kind: RescueKind.scope,
      forecasts: scope.forecasts,
      finish: scope.finish,
      cost: -(dropped?.budget ?? 0),
      subject: dropped?.name ?? '',
    ),
  ];
}
