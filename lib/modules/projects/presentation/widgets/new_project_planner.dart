import 'new_project_deliverable.dart';
import 'new_project_extras.dart';
import 'new_project_ui.dart';

/// The work plan while a project is being set up: what will be delivered,
/// the tasks under it, and someone's face on each task.
class WorkPlanner extends ConsumerStatefulWidget {
  const WorkPlanner({super.key});

  @override
  ConsumerState<WorkPlanner> createState() => _WorkPlannerState();
}

class _WorkPlannerState extends ConsumerState<WorkPlanner> {
  /// Whoever is being given tasks: tapping a task's face gives it to them.
  String? _giver;
  var _list = false;

  @override
  Widget build(BuildContext context) {
    final d = ref.watch(newProjectProvider.select((s) => s.draft));
    final n = ref.read(newProjectProvider.notifier);
    final plan = d.plan!;
    final team = d.workers;
    final giver = team.contains(_giver) ? _giver : null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: DesignSpace.item,
      children: [
        if (team.length > 1)
          _TeamStrip(
            giver: giver,
            onGiver: (id) => setState(() => _giver = id),
          ),
        for (final (i, item) in plan.deliverables.indexed)
          PlannedDeliverable(
            item,
            key: ValueKey(item.key),
            at: i,
            giver: giver,
          ),
        ProjectAdd(context.tr('project.te.add_deliverable'), n.addDeliverable),
        ProjectAdd(
          context.tr('project.wp.add_list'),
          () => setState(() => _list = !_list),
          icon: TmsIcons.importList,
        ),
        if (_list)
          WorkListBox(
            action: context.tr('project.wp.add_these'),
            onDone: (list) {
              n.addList(list);
              setState(() => _list = false);
            },
          ),
        const WorkPlanExtras(),
      ],
    );
  }
}

/// The team with how much each has, to give out the work from.
class _TeamStrip extends ConsumerWidget {
  const _TeamStrip({required this.giver, required this.onGiver});
  final String? giver;
  final ValueChanged<String?> onGiver;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final d = ref.watch(newProjectProvider.select((s) => s.draft));
    final people = ref.watch(newProjectPeopleProvider);
    final plan = d.plan!;
    final team = d.workers;
    final free = [
      for (final item in plan.deliverables)
        for (final t in item.tasks)
          if (!team.contains(t.owner)) t,
    ].length;
    return ProjectCard(
      children: [
        Text(
          giver != null
              ? context.tr(
                  'project.wp.brush_on',
                  namedArgs: {'name': people.firstOf(giver!)},
                )
              : free > 0
              ? context.plural('project.wp.free', free)
              : context.tr('project.wp.brush_off'),
          style: const TextStyle(height: 1.4),
        ),
        TmsChipRow(
          padding: 0,
          children: [
            for (final id in team)
              () {
                final load = plan.loadOf(id);
                final work = load.count == 0
                    ? context.tr('project.wp.no_load')
                    : context.plural(
                        'project.wp.load',
                        load.count,
                        namedArgs: {'days': '${load.days}'},
                      );
                return TmsChip(
                  label: '${people.firstOf(id)} · $work',
                  leading: PersonFace(
                    people.nameOf(id),
                    size: 24,
                    photo: people.photoOf(id),
                  ),
                  selected: giver == id,
                  onTap: () => onGiver(giver == id ? null : id),
                );
              }(),
          ],
        ),
        DesignButton(
          context.tr('project.wp.share'),
          icon: TmsIcons.people,
          secondary: true,
          onPressed: ref.read(newProjectProvider.notifier).shareOut,
        ),
      ],
    );
  }
}

/// Type or paste the work, one task per line.
class WorkListBox extends ConsumerStatefulWidget {
  const WorkListBox({super.key, required this.action, required this.onDone});
  final String action;
  final ValueChanged<List<TemplateDeliverable>> onDone;

  @override
  ConsumerState<WorkListBox> createState() => _WorkListBoxState();
}

class _WorkListBoxState extends ConsumerState<WorkListBox> {
  var _text = '';

  @override
  Widget build(BuildContext context) {
    final name = ref.watch(newProjectProvider.select((s) => s.draft.name));
    final list = parseWorkList(
      _text,
      name.trim().isEmpty
          ? context.tr('project.wp.list_fallback')
          : name.trim(),
    );
    final tasks = list.fold(0, (n, d) => n + d.tasks.length);
    return ProjectCard(
      children: [
        DesignLabel(context.tr('project.wp.list_hint')),
        TmsTextField(
          label: context.tr('project.wp.list'),
          hideLabel: true,
          hint: context.tr('project.wp.list_ph'),
          fillColor: context.background,
          minLines: 7,
          maxLines: 14,
          keyboardType: TextInputType.multiline,
          onChanged: (v) => setState(() => _text = v),
        ),
        if (tasks > 0)
          DesignLabel(
            context.tr(
              'project.wp.list_count',
              namedArgs: {'d': '${list.length}', 't': '$tasks'},
            ),
          ),
        DesignButton(
          widget.action,
          icon: TmsIcons.check,
          onPressed: tasks == 0 ? null : () => widget.onDone(list),
        ),
      ],
    );
  }
}
