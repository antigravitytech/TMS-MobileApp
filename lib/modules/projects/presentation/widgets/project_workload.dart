import '../../domain/project_capacity.dart';
import 'project_capacity_cards.dart';
import 'project_ui.dart';

/// Every plan with this project's own copy in place of the listed one, so
/// a change here shows at once.
List<NamedPlan> plansWith(ProjectDetail p, List<NamedPlan> plans) => [
  for (final x in plans)
    if (x.plan.projectId != p.plan.projectId) x,
  (plan: p.plan, name: p.name),
];

/// How full everyone's next six weeks are across all projects, who has too
/// much, and at the Advanced level help asked for from other teams.
class ProjectWorkload extends ConsumerWidget {
  const ProjectWorkload(this.project, {super.key});
  final ProjectDetail project;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = project;
    final capacity = ref.watch(projectCapacityProvider);
    final data = capacity.value;
    if (data == null) {
      return ProjectCard(
        title: context.tr('project.workload_by_week'),
        children: [
          if (capacity.hasError) ...[
            DesignLabel(projectErrorText(context, capacity.error!)),
            DesignButton(
              context.tr('workspaces.try_again'),
              secondary: true,
              onPressed: () => ref.invalidate(projectCapacityProvider),
            ),
          ] else
            const Center(child: CircularProgressIndicator()),
        ],
      );
    }
    final plans = plansWith(p, data.plans);
    final people = {
      if (p.info.ownerId.isNotEmpty) p.info.ownerId,
      for (final t in p.plan.tasks)
        if (t.owner.isNotEmpty) t.owner,
    };
    final conflicts = capacityConflicts(people, p.team, plans, data.leave);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: DesignSpace.item,
      children: [
        ProjectCard(
          title: context.tr('project.workload_by_week'),
          spacing: 14,
          children: [
            DesignLabel(context.tr('project.workload_note')),
            for (final who in people)
              _PersonWeeks(p, who, plans: plans, leave: data.leave),
            for (final key in const ['room', 'near', 'over', 'leave'])
              DesignLabel(context.tr('project.legend_$key')),
          ],
        ),
        if (conflicts.isNotEmpty)
          ProjectCard(
            title: context.tr('project.capacity_conflicts'),
            spacing: 14,
            children: [for (final c in conflicts) CapacityConflictRow(p, c)],
          ),
        if (p.plan.advanced) CapacityExchange(p),
      ],
    );
  }
}

class _PersonWeeks extends StatelessWidget {
  const _PersonWeeks(
    this.project,
    this.who, {
    required this.plans,
    required this.leave,
  });
  final ProjectDetail project;
  final String who;
  final List<NamedPlan> plans;
  final List<Leave> leave;

  void _open(BuildContext context, DateTime week, WeekLoad load) =>
      designSheet<void>(
        context,
        title: context.tr(
          'project.load_title',
          namedArgs: {
            'name': project.nameOf(who),
            'date': projectDay(context, week),
          },
        ),
        builder: (sheet) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: DesignSpace.item,
          children: [
            Text(_hours(sheet, load)),
            for (final l in leave)
              if (l.person == who &&
                  !l.from.isAfter(addDays(week, 4)) &&
                  !l.to.isBefore(week))
                ProjectNote(
                  '${projectShortDay(sheet, l.from)} – '
                  '${projectShortDay(sheet, l.to)}',
                  title: l.reason,
                  icon: TmsIcons.calendar,
                ),
            if (load.items.isEmpty)
              DesignLabel(sheet.tr('project.nothing_booked')),
            for (final i in load.items)
              Row(
                spacing: 10,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [Text(i.task), DesignLabel(i.project)],
                    ),
                  ),
                  Text(
                    sheet.tr(
                      'project.ts.hours',
                      namedArgs: {'n': '${i.hours.round()}'},
                    ),
                  ),
                ],
              ),
            DesignLabel(sheet.tr('project.load_note')),
          ],
        ),
      );

  static String _hours(BuildContext context, WeekLoad load) => context.tr(
    'project.hours_of',
    namedArgs: {'h': '${load.hours.round()}', 'cap': '${load.capacity}'},
  );

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: 8,
    children: [
      Row(
        spacing: 8,
        children: [
          PersonFace(
            project.nameOf(who),
            size: 26,
            photo: project.photoOf(who),
          ),
          Expanded(
            child: Text(
              project.nameOf(who),
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
      Row(
        spacing: 5,
        children: [
          for (final week in comingWeeks(6))
            if (weekLoad(who, week, plans, leave) case final load)
              Expanded(
                child: Semantics(
                  button: true,
                  label:
                      '${projectDay(context, week)}, ${_hours(context, load)}',
                  excludeSemantics: true,
                  child: InkWell(
                    onTap: () => _open(context, week, load),
                    borderRadius: BorderRadius.circular(9),
                    child: Column(
                      spacing: 4,
                      children: [
                        Container(
                          height: 44,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: load.away
                                ? context.raised
                                : switch (load.share) {
                                    > 1 => DesignColor.red,
                                    >= .8 => DesignColor.amber,
                                    _ => DesignColor.green,
                                  }.withValues(
                                    alpha: .18 + load.share.clamp(0, 1) * .3,
                                  ),
                            borderRadius: BorderRadius.circular(9),
                          ),
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              load.away
                                  ? context.tr('project.away')
                                  : percentText(context, load.share),
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            projectShortDay(context, week),
                            style: TextStyle(
                              fontSize: 10.5,
                              color: context.muted,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
        ],
      ),
    ],
  );
}
