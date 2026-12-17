import '../../../../router/tms_routes.dart';
import '../../../../shared/widgets/tms_dropdown_field.dart';
import '../../../../shared/widgets/tms_option_sheet.dart';
import '../../../tasks/application/tasks_controller.dart';
import '../../../tasks/domain/task.dart';
import '../../../tasks/presentation/widgets/task_labels.dart';
import '../../application/project_links_controller.dart';
import 'project_task_actions.dart';
import 'project_task_sheet.dart';
import 'project_ui.dart';

part 'project_work_rows.dart';

enum _Show { all, today, upcoming, waiting, done }

enum _Sort { dueSoon, newest, oldest, name }

/// The plan's tasks, to filter, add to, open and tick off.
class ProjectWorkTab extends ConsumerStatefulWidget {
  const ProjectWorkTab(this.project, {super.key});
  final ProjectDetail project;

  @override
  ConsumerState<ProjectWorkTab> createState() => _ProjectWorkTabState();
}

class _ProjectWorkTabState extends ConsumerState<ProjectWorkTab> {
  var _show = _Show.all;
  var _sort = _Sort.dueSoon;

  /// The one deliverable shown, or empty for all.
  var _deliverable = '';

  ProjectDetail get _p => widget.project;

  bool _shown(PlanTask t, _Show show) {
    final due = _p.schedule[t.id]?.end;
    final now = today();
    return switch (show) {
      _Show.all => true,
      _Show.done => t.state == PlanTaskState.done,
      _Show.waiting =>
        t.state == PlanTaskState.blocked ||
            _p.plan.deliverable(t.deliverable)?.state ==
                DeliverableState.submitted,
      _ when t.state == PlanTaskState.done || due == null => false,
      _Show.today => !due.isAfter(now),
      _Show.upcoming =>
        due.isAfter(now) && !due.isAfter(addWorkingDays(now, 5)),
    };
  }

  /// Tasks are appended as they are made, so their place in the plan is the
  /// order they were added in.
  List<PlanTask> _sorted(List<PlanTask> tasks) {
    final place = {for (final (i, t) in _p.plan.tasks.indexed) t.id: i};
    int added(PlanTask a, PlanTask b) => place[a.id]!.compareTo(place[b.id]!);
    final far = DateTime(9999);
    return [...tasks]..sort(
      (a, b) => switch (_sort) {
        _Sort.name => a.title.toLowerCase().compareTo(b.title.toLowerCase()),
        _Sort.newest => added(b, a),
        _Sort.oldest => added(a, b),
        _Sort.dueSoon => switch ((_p.schedule[a.id]?.end ?? far).compareTo(
          _p.schedule[b.id]?.end ?? far,
        )) {
          0 => added(a, b),
          final order => order,
        },
      },
    );
  }

  Future<void> _pickDeliverable() async {
    final picked = await showTmsOptionSheet<String>(
      context,
      title: context.tr('project.deliverable'),
      selected: _deliverable,
      options: [
        (value: '', label: context.tr('project.all_deliverables')),
        for (final d in _p.plan.deliverables)
          if (!d.cancelled) (value: d.id, label: d.name),
      ],
    );
    if (picked != null && mounted) setState(() => _deliverable = picked);
  }

  Future<void> _pickSort() async {
    final picked = await showTmsOptionSheet<_Sort>(
      context,
      title: context.tr('project.sort.title'),
      selected: _sort,
      options: [
        for (final s in _Sort.values)
          (value: s, label: context.tr('project.sort.${s.name}')),
      ],
    );
    if (picked != null && mounted) setState(() => _sort = picked);
  }

  @override
  Widget build(BuildContext context) {
    final plan = _p.plan;
    final live = [
      for (final t in plan.tasks)
        if (t.state != PlanTaskState.cancelled) t,
    ];
    // The deliverable may have been taken off the plan since.
    final only = plan.deliverable(_deliverable);
    final tasks = _sorted([
      for (final t in live)
        if (_shown(t, _show) && (only == null || t.deliverable == only.id)) t,
    ]);
    final phased =
        !plan.simple &&
        plan.deliverables.any((d) => (d.phase ?? '').isNotEmpty);
    String phase(PlanTask t) =>
        switch (plan.deliverable(t.deliverable)?.phase) {
          final name? when name.isNotEmpty => name,
          _ => context.tr('project.other'),
        };
    final others = _show == _Show.all && only == null
        ? ref.watch(otherTasksProvider(_p.id))
        : const <TaskItem>[];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: DesignSpace.item,
      children: [
        TmsChipRow(
          padding: 0,
          children: [
            for (final show in _Show.values)
              TmsChip(
                label: context.tr('project.filter.${show.name}'),
                count: live.where((t) => _shown(t, show)).length,
                selected: show == _show,
                onTap: () => setState(() => _show = show),
              ),
          ],
        ),
        TmsChipRow(
          padding: 0,
          children: [
            TmsChip(
              label: context.tr('project.sort.${_sort.name}'),
              icon: TmsIcons.filter,
              trailingIcon: TmsIcons.chevronDown,
              onTap: _pickSort,
            ),
            if (plan.deliverables.length > 1)
              TmsChip(
                label: only?.name ?? context.tr('project.all_deliverables'),
                selected: only != null,
                trailingIcon: TmsIcons.chevronDown,
                onTap: _pickDeliverable,
              ),
          ],
        ),
        if (_p.addable.isNotEmpty) _QuickAdd(_p),
        if (tasks.isEmpty)
          DesignEmpty(
            context.tr('project.nothing_here'),
            '',
            icon: TmsIcons.checkSquare,
          )
        else if (phased)
          for (final name in {for (final t in tasks) phase(t)}) ...[
            DesignTitle(name),
            _TaskList(_p, [
              for (final t in tasks)
                if (phase(t) == name) t,
            ]),
          ]
        else
          _TaskList(_p, tasks),
        if (others.isNotEmpty) _OtherTasks(others),
      ],
    );
  }
}
