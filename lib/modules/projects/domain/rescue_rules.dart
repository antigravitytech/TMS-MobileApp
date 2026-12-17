import 'plan_schedule.dart';
import 'project_plan.dart';
import 'work_calendar.dart';

enum RescueKind { keep, capacity, scope }

/// The contractor rate assumed for added capacity, in naira an hour.
const contractorRate = 7500.0;

typedef LateMilestone = ({String id, String name, DateTime at, DateTime due});

/// One way to recover a late milestone, worked out without touching the
/// plan.
class RescueOption {
  const RescueOption({
    required this.kind,
    required this.changes,
    required this.forecasts,
    this.finish,
    this.cost = 0,
    this.subjects = const [],
    this.deliverable,
  });

  final RescueKind kind;
  final Map<String, TaskOverride> changes;

  /// When each milestone would be reached, by id.
  final Map<String, DateTime?> forecasts;
  final DateTime? finish;

  /// Naira added, or saved when negative.
  final double cost;

  /// The tasks made shorter, or the deliverable left out, by name.
  final List<String> subjects;

  /// The deliverable left out.
  final String? deliverable;
}

typedef RescuePlan = ({
  LateMilestone late,
  List<RescueOption> options,
  RescueOption? best,
});

/// Three ways to recover the latest milestone, or null when none is late.
RescuePlan? rescuePlan(ProjectPlan p, {DateTime? asOf}) {
  final schedule = PlanSchedule.of(p, asOf: asOf);
  if (!schedule.ok) return null;
  LateMilestone? late;
  var most = 0;
  for (final m in p.milestones) {
    final slip = p.milestoneSlip(m, schedule);
    final at = p.milestoneForecast(m, schedule);
    final due = p.milestoneReference(m);
    if (at == null || due == null || !at.isAfter(due) || p.milestoneDone(m)) {
      continue;
    }
    if (late == null || slip > most) {
      most = slip;
      late = (id: m.id, name: m.name, at: at, due: due);
    }
  }
  if (late == null) return null;
  final critical = [
    for (final t in p.tasks)
      if (t.open)
        if (schedule[t.id] case final slot? when slot.critical && slot.days > 2)
          t,
  ].take(2).toList();
  final optional = p.deliverables.where((d) => !d.accepted).lastOrNull;
  RescueOption option(
    RescueKind kind, {
    Map<String, TaskOverride> changes = const {},
    double cost = 0,
    List<String> subjects = const [],
    String? deliverable,
  }) {
    final s = PlanSchedule.of(p, overrides: changes, asOf: asOf);
    return RescueOption(
      kind: kind,
      changes: changes,
      cost: cost,
      subjects: subjects,
      deliverable: deliverable,
      finish: s.ok ? s.finish : p.start,
      forecasts: {
        for (final m in p.milestones) m.id: p.milestoneForecast(m, s),
      },
    );
  }

  final options = [
    option(RescueKind.keep),
    option(
      RescueKind.capacity,
      changes: {
        for (final t in critical)
          t.id: overrideTask(duration: (t.duration * .7).ceil()),
      },
      cost: critical.fold(
        0,
        (sum, t) => sum + ((t.effort ?? 0) * .5).round() * contractorRate,
      ),
      subjects: [for (final t in critical) t.title],
    ),
    option(
      RescueKind.scope,
      changes: {
        for (final t in p.tasks)
          if (t.deliverable == optional?.id)
            t.id: overrideTask(cancelled: true),
      },
      cost: -(optional?.budget ?? 0),
      subjects: [if (optional != null) optional.name],
      deliverable: optional?.id,
    ),
  ];
  final recovers = [
    for (final o in options)
      if (o.forecasts[late.id] case final at? when !at.isAfter(late.due)) o,
  ]..sort((a, b) => a.cost.compareTo(b.cost));
  return (late: late, options: options, best: recovers.firstOrNull);
}

typedef WeeklyReport = ({
  List<String> accepted,
  List<(String, DateTime)> due,
  List<(String, DateTime?)> overdue,
  List<(String, String)> blocked,
  List<String> reviews,
  List<String> decisions,
  List<String> changes,
});

/// The facts in this week's report: what was accepted in the last week,
/// what is due in the next, and what is late or waiting on someone.
WeeklyReport weeklyReport(
  ProjectPlan p,
  PlanSchedule schedule, {
  DateTime? asOf,
}) {
  final now = asOf ?? today();
  final since = addDays(now, -7);
  final until = addWorkingDays(now, 5);
  final open = [
    for (final t in p.tasks)
      if (t.open)
        if (schedule[t.id] case final slot?) (t.title, slot.end),
  ];
  return (
    accepted: [
      for (final d in p.deliverables)
        if (d.accepted)
          if (d.acceptedAt case final at? when !at.isBefore(since)) d.name,
    ],
    due: [
      for (final t in open)
        if (t.$2.isAfter(now) && !t.$2.isAfter(until)) t,
    ],
    overdue: [
      for (final d in p.deliverables)
        if (d.due case final due?
            when due.isBefore(now) && !d.cancelled && !d.accepted)
          (d.name, due),
      for (final t in open)
        if (t.$2.isBefore(now)) (t.$1, null),
    ],
    blocked: [
      for (final t in p.tasks)
        if (t.state == PlanTaskState.blocked)
          (t.title, t.blocker?.reason ?? ''),
    ],
    reviews: [
      for (final d in p.deliverables)
        if (d.state == DeliverableState.submitted) d.name,
    ],
    decisions: [
      for (final d in p.decisions)
        if (!d.decided) d.title,
    ],
    changes: [
      for (final c in p.changes)
        if (c.status == ChangeStatus.pending) c.title,
    ],
  );
}

typedef RippleMove = ({String name, DateTime before, DateTime after, int days});

/// What a slip of [days] working days on task [id] would move, without
/// touching the plan. Null when the plan can't be scheduled.
({List<RippleMove> milestones, DateTime before, DateTime after, int days})?
ripple(ProjectPlan p, String id, int days, {DateTime? asOf}) {
  final now = PlanSchedule.of(p, asOf: asOf);
  final slot = now[id];
  if (!now.ok || slot == null) return null;
  final then = PlanSchedule.of(
    p,
    overrides: {
      id: overrideTask(start: addWorkingDays(slot.start, days), unlinked: true),
    },
    asOf: asOf,
  );
  if (!then.ok) return null;
  return (
    milestones: [
      for (final m in p.milestones)
        if ((p.milestoneForecast(m, now), p.milestoneForecast(m, then)) case (
          final a?,
          final b?,
        ) when a != b)
          (name: m.name, before: a, after: b, days: workDiff(a, b)),
    ],
    before: now.finish!,
    after: then.finish!,
    days: workDiff(now.finish!, then.finish!),
  );
}
