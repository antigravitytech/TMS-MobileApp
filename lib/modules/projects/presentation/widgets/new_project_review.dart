import '../../domain/project_wizard.dart' show BuiltPlan;
import 'new_project_ui.dart';

/// What will be created, to check before creating it.
class ReviewStep extends ConsumerWidget {
  const ReviewStep({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(newProjectProvider);
    final n = ref.read(newProjectProvider.notifier);
    final people = ref.watch(newProjectPeopleProvider);
    final d = state.draft;
    final work = n.work;
    final built = n.preview(work?.name ?? '');
    if (work == null || built == null) return const SizedBox.shrink();
    final stuck = n.stuck(built);
    final late = built.lateBy(d.due);
    void edit() => n.goTo(ProjectStep.work);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: DesignSpace.item,
      children: [
        if (stuck.isNotEmpty)
          ProjectNote(
            context.tr(
              'project.new.stuck_body',
              namedArgs: {'name': people.nameOf(stuck.first)},
            ),
            title: context.tr('project.new.stuck_title'),
            actions: [
              for (final m
                  in d.team
                      .where((m) => m.id != d.owner && m.role != 'viewer')
                      .take(3))
                KitMiniButton(
                  context.tr(
                    'project.new.make_pm',
                    namedArgs: {'name': people.firstOf(m.id)},
                  ),
                  onPressed: () => n.setRole(m.id, 'project_manager'),
                ),
            ],
          ),
        if (late > 0)
          ProjectNote(
            context.plural(
              'project.pv.too_early_body',
              late,
              namedArgs: {
                'due': projectDay(context, d.due),
                'finish': projectDay(context, built.finish),
              },
            ),
            title: context.tr('project.pv.too_early_title'),
            actions: [
              KitMiniButton(context.tr('project.pv.shorten'), onPressed: edit),
            ],
          ),
        ProjectCard(
          title: d.name.trim(),
          action: KitTag(modeName(context, d.mode)),
          children: [
            if ((d.outcome.trim().isEmpty ? work.purpose : d.outcome.trim())
                case final text when text.isNotEmpty)
              Text(text, style: const TextStyle(height: 1.4)),
            if (state.modified)
              DesignLabel(context.tr('project.te.customised')),
            ProjectFact(
              context.tr('project.pv.dates'),
              '${projectDay(context, built.start)} → '
              '${projectDay(context, built.finish)}',
            ),
            if (d.due != null)
              ProjectFact(
                context.tr('project.pv.needed_by'),
                projectDay(context, d.due),
              ),
            ProjectFact(context.tr('project.pv.owner'), people.nameOf(d.owner)),
            ProjectFact(
              context.tr('project.pv.accepts'),
              [for (final id in state.confirmers) people.nameOf(id)].join(', '),
            ),
            DesignButton(
              context.tr('project.te.back_to_edit'),
              icon: TmsIcons.edit,
              secondary: true,
              onPressed: edit,
            ),
          ],
        ),
        FigureGrid([
          for (final (key, value) in [
            ('deliverables', '${built.deliverableCount}'),
            ('tasks', '${built.taskCount}'),
            ('working_days', '${built.workingDays}'),
            ('finish', projectShortDay(context, built.finish)),
          ])
            ProjectFigure(context.tr('project.pv.$key'), value),
        ]),
        DesignTitle(context.tr('project.pv.timeline')),
        for (final (i, item) in built.document.deliverables.indexed)
          _Planned(i + 1, item, built: built, people: people),
        ProjectCard(
          title: context.plural(
            'project.pv.automations',
            work.automations.length,
          ),
          children: [
            if (work.automations.isEmpty)
              DesignLabel(context.tr('project.none')),
            for (final rule in work.automations)
              Text('• ${context.tr('project.rule.$rule')}'),
          ],
        ),
        ProjectCard(
          title: context.plural('project.pv.risks', work.risks.length),
          children: [
            if (work.risks.isEmpty) DesignLabel(context.tr('project.none')),
            for (final r in work.risks) Text('• ${r.title}'),
          ],
        ),
        DesignLabel(context.tr('project.pv.note')),
        DesignSection(
          children: [
            for (final m in d.team)
              DesignTile(
                title: people.nameOf(m.id),
                leading: PersonFace(
                  people.nameOf(m.id),
                  photo: people.photoOf(m.id),
                ),
                subtitle: roleName(
                  context,
                  m.id == d.owner ? 'project_manager' : m.role,
                ),
                trailing: const SizedBox.shrink(),
              ),
            for (final i in d.invites)
              DesignTile(
                title: i.email,
                icon: TmsIcons.email,
                subtitle: roleName(context, i.role),
                trailing: const SizedBox.shrink(),
              ),
          ],
        ),
        if (d.invites.isNotEmpty)
          DesignLabel(
            context.plural('project.new.invites_go', d.invites.length),
          ),
      ],
    );
  }
}

/// A deliverable in the timeline with when each of its tasks runs.
class _Planned extends StatelessWidget {
  const _Planned(
    this.number,
    this.item, {
    required this.built,
    required this.people,
  });
  final int number;
  final Deliverable item;
  final BuiltPlan built;
  final NewProjectPeople people;

  @override
  Widget build(BuildContext context) {
    final plan = built.document;
    final milestone = plan.milestones
        .where((m) => m.deliverables.contains(item.id))
        .firstOrNull;
    return ProjectCard(
      title: '$number. ${item.name}',
      action: KitTag(projectShortDay(context, item.due)),
      children: [
        DesignLabel(people.nameOf(item.owner)),
        if (milestone != null) StateChip(milestone.name, DesignColor.amber),
        for (final t in plan.tasksOf(item.id))
          if (built.schedule[t.id] case final slot?)
            Row(
              spacing: 10,
              children: [
                Expanded(child: Text(t.title)),
                Text(
                  '${projectShortDay(context, slot.start)} – '
                  '${projectShortDay(context, slot.end)}',
                  style: TextStyle(fontSize: 12, color: context.muted),
                ),
              ],
            ),
      ],
    );
  }
}
