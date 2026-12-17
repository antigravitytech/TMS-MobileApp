import 'project_deliverable_sheet.dart';
import 'project_task_sheet.dart';
import 'project_ui.dart';

/// The deliverables behind the outcome. The ones expected late, or stuck,
/// show the work that holds them up.
class PromiseMap extends ConsumerWidget {
  const PromiseMap(this.project, {super.key});
  final ProjectDetail project;

  bool _threatened(Deliverable d) {
    final (p, plan) = (project, project.plan);
    if (!p.schedule.ok || d.accepted || d.cancelled) return false;
    if (plan.tasksOf(d.id).any((t) => t.state == PlanTaskState.blocked)) {
      return true;
    }
    final at = plan.deliverableForecast(d, p.schedule);
    final m = plan.milestones
        .where((m) => m.deliverables.contains(d.id))
        .firstOrNull;
    final ref = m == null ? d.due : plan.milestoneReference(m);
    return at != null && ref != null && at.isAfter(ref);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final (p, plan) = (project, project.plan);
    final hot = {
      for (final d in plan.deliverables)
        if (_threatened(d)) d.id,
    };
    return ProjectCard(
      title: context.tr('project.pm.title'),
      spacing: 8,
      children: [
        if (plan.outcome.isNotEmpty)
          Text(
            plan.outcome,
            style: const TextStyle(height: 1.4, fontWeight: FontWeight.w600),
          ),
        if (hot.isEmpty) DesignLabel(context.tr('project.pm.none')),
        for (final d in plan.deliverables) ...[
          InkWell(
            onTap: () => showDeliverable(context, ref, p.id, d.id),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Row(
                spacing: 10,
                children: [
                  Icon(
                    hot.contains(d.id)
                        ? TmsIcons.warning
                        : TmsIcons.deliverable,
                    size: 18,
                    color: hot.contains(d.id)
                        ? DesignColor.red
                        : deliverableColor(context, plan.shownState(d)),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          d.name,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        DesignLabel(
                          [
                            if (hot.contains(d.id))
                              context.tr('project.pm.threatened'),
                            deliverableStateName(context, plan.shownState(d)),
                          ].join(' · '),
                          color: hot.contains(d.id) ? DesignColor.red : null,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (hot.contains(d.id))
            for (final t in plan.tasksOf(d.id))
              if (t.open) _HeldTask(p, t),
        ],
        DesignLabel(context.tr('project.pm.note')),
      ],
    );
  }
}

class _HeldTask extends ConsumerWidget {
  const _HeldTask(this.project, this.task);
  final ProjectDetail project;
  final PlanTask task;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final (p, t) = (project, task);
    final slot = p.schedule[t.id];
    final blocked = t.state == PlanTaskState.blocked;
    final critical = slot?.critical ?? false;
    return InkWell(
      onTap: () => showPlanTask(context, ref, p.id, t.id),
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(28, 6, 0, 6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(t.title),
            DesignLabel(
              [
                if (blocked) context.tr('project.work.blocked'),
                if (critical) context.tr('project.critical'),
                p.firstName(t.owner),
                context.tr(
                  'project.ends',
                  namedArgs: {'date': projectShortDay(context, slot?.end)},
                ),
              ].join(' · '),
              color: blocked || critical ? DesignColor.red : null,
            ),
          ],
        ),
      ),
    );
  }
}
