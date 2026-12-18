part of 'project_work_tab.dart';

class _TaskList extends StatelessWidget {
  const _TaskList(this.project, this.tasks);
  final ProjectDetail project;
  final List<PlanTask> tasks;

  @override
  Widget build(BuildContext context) => DesignSection(
    children: [
      for (final t in tasks) ProjectTaskRow(project, t, key: ValueKey(t.id)),
    ],
  );
}

/// A task: a circle to tick it off, what it belongs to and waits for, when
/// it's due and who has it.
class ProjectTaskRow extends ConsumerWidget {
  const ProjectTaskRow(this.project, this.task, {super.key});
  final ProjectDetail project;
  final PlanTask task;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final (p, t) = (project, task);
    final done = t.state == PlanTaskState.done;
    final d = p.plan.deliverable(t.deliverable);
    final due = p.schedule[t.id]?.end;
    final late = !done && due != null && due.isBefore(today());
    final waits = t.state == PlanTaskState.todo && t.earlyStart == null
        ? p.plan.waitingOn(t)
        : const <PlanTask>[];
    final small = TextStyle(fontSize: 12.5, color: context.muted);
    return InkWell(
      onTap: () => showPlanTask(context, ref, p.id, t.id),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(4, 8, 14, 8),
        child: Row(
          spacing: 4,
          children: [
            IconButton(
              tooltip: context.tr(
                done ? 'project.reopen' : 'project.mark_done',
              ),
              icon: Icon(
                done ? TmsIcons.checkCircleFilled : TmsIcons.circle,
                size: 24,
                color: done
                    ? DesignColor.green
                    : context.muted.withValues(alpha: p.mayMove(t) ? 1 : .4),
              ),
              onPressed: !p.mayMove(t)
                  ? null
                  : () => moveProjectTask(
                      context,
                      ref,
                      p,
                      t,
                      done ? PlanTaskState.doing : PlanTaskState.done,
                    ),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 3,
                children: [
                  Text(
                    t.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w600,
                      color: done ? context.muted : null,
                      decoration: done ? TextDecoration.lineThrough : null,
                    ),
                  ),
                  if (d != null)
                    Text(
                      [
                        d.name,
                        if ((d.phase ?? '').isNotEmpty) d.phase!,
                      ].join(' · '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: small,
                    ),
                  if (waits.isNotEmpty)
                    Text(
                      context.tr(
                        'project.waits_for',
                        namedArgs: {'name': waits.first.title},
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: small.copyWith(color: DesignColor.amber),
                    ),
                  Row(
                    spacing: 8,
                    children: [
                      Text(
                        due == null
                            ? context.tr('project.no_date')
                            : projectShortDay(context, due),
                        style: small.copyWith(
                          color: late ? DesignColor.red : null,
                          fontWeight: late ? FontWeight.w700 : null,
                        ),
                      ),
                      if (t.state == PlanTaskState.blocked ||
                          t.state == PlanTaskState.doing)
                        StateChip(
                          taskStateName(context, t.state),
                          taskStateColor(context, t.state),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 6),
            Tooltip(
              message: p.nameOf(t.owner),
              child: PersonFace(p.nameOf(t.owner), photo: p.photoOf(t.owner)),
            ),
          ],
        ),
      ),
    );
  }
}

/// Adds a task without leaving the list. A team lead adds to the
/// deliverables they own, a project manager to any.
class _QuickAdd extends ConsumerStatefulWidget {
  const _QuickAdd(this.project);
  final ProjectDetail project;

  @override
  ConsumerState<_QuickAdd> createState() => _QuickAddState();
}

class _QuickAddState extends ConsumerState<_QuickAdd> {
  final _title = TextEditingController();
  String? _deliverable, _owner;
  var _busy = false;

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  Future<void> _add(String deliverable, String owner) async {
    final title = _title.text.trim();
    if (title.isEmpty || _busy) return;
    setState(() => _busy = true);
    final saved = await saveProject(
      context,
      ref,
      widget.project.id,
      (e) => e.addTask(title: title, deliverable: deliverable, owner: owner),
    );
    if (!mounted) return;
    if (saved) _title.clear();
    setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.project;
    final ids = [for (final d in p.addable) d.id];
    final deliverable = ids.contains(_deliverable) ? _deliverable! : ids.first;
    final team = p.team.isEmpty ? [p.me] : p.team;
    final owner = team.contains(_owner)
        ? _owner!
        : team.contains(p.me)
        ? p.me
        : team.first;
    final typed = _title.text.trim().isNotEmpty;
    return DesignCard(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: DesignSpace.item,
        children: [
          Row(
            spacing: 8,
            children: [
              Expanded(
                child: TmsTextField(
                  label: context.tr('project.quick_add'),
                  hint: context.tr('project.quick_add'),
                  hideLabel: true,
                  controller: _title,
                  enabled: !_busy,
                  fillColor: context.background,
                  onChanged: (_) => setState(() {}),
                  onSubmitted: (_) => _add(deliverable, owner),
                ),
              ),
              KitIconButton(
                icon: TmsIcons.add,
                tooltip: context.tr('project.add_task'),
                primary: true,
                onPressed: () => _add(deliverable, owner),
              ),
            ],
          ),
          // Only asked once there is a task to place.
          if (typed) ...[
            if (ids.length > 1)
              TmsDropdownField<String>(
                label: context.tr('project.deliverable'),
                value: deliverable,
                options: ids,
                format: (id) => p.plan.deliverable(id)?.name ?? '',
                onChanged: (id) => setState(() => _deliverable = id),
              ),
            TmsDropdownField<String>(
              label: context.tr('project.owner'),
              value: owner,
              options: team,
              format: p.nameOf,
              onChanged: (id) => setState(() => _owner = id),
            ),
          ],
        ],
      ),
    );
  }
}

/// Tasks given on the project outside its plan.
class _OtherTasks extends ConsumerWidget {
  const _OtherTasks(this.tasks);
  final List<TaskItem> tasks;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 8,
    children: [
      DesignTitle(context.tr('project.other_tasks')),
      DesignLabel(context.tr('project.other_tasks_hint')),
      DesignSection(
        children: [
          for (final t in tasks)
            DesignTile(
              title: t.title,
              subtitle: [
                taskStatusText(context, t.status),
                if (t.due case final due?) projectShortDay(context, due),
              ].join(' · '),
              leading: PersonFace(
                t.assignee?.name ?? '—',
                photo: t.assignee?.photo,
              ),
              onTap: () {
                ref.read(openedTaskProvider.notifier).open(t);
                TmsRoute.task.open(context);
              },
            ),
        ],
      ),
    ],
  );
}
