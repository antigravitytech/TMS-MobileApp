part of 'project_task_sheet.dart';

/// Who does the task, when, what it waits for and what can be done with it.
class _TaskDetails extends ConsumerWidget {
  const _TaskDetails({
    super.key,
    required this.project,
    required this.task,
    required this.mayEdit,
    required this.onSave,
    required this.onWaitFor,
    required this.onOpen,
    required this.onLeave,
  });
  final ProjectDetail project;
  final PlanTask task;
  final bool mayEdit;
  final void Function(void Function(PlanEditor e) change) onSave;
  final VoidCallback onWaitFor;
  final ValueChanged<String> onOpen;

  /// Closes the sheet, then does something on the page.
  final void Function(void Function(BuildContext page, WidgetRef ref) next)
  onLeave;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final (p, t) = (project, task);
    final plan = p.plan;
    final slot = p.schedule[t.id];
    final d = plan.deliverable(t.deliverable);
    final people = personChoices(p, t.owner);
    final held = plan.startBlocked(t, PlanTaskState.doing);
    final waits = plan.waitingOn(t);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: DesignSpace.field,
      children: [
        if (mayEdit)
          TmsDropdownField<String>(
            label: context.tr('project.ts.owner'),
            value: t.owner,
            options: [for (final (id, _) in people) id],
            format: p.nameOf,
            onChanged: (to) {
              if (to != t.owner) onSave((e) => e.giveTask(t.id, to));
            },
          )
        else
          ProjectFact(context.tr('project.ts.owner'), p.nameOf(t.owner)),
        if (mayEdit)
          SavedField(
            label: context.tr('project.ts.duration'),
            value: '${t.duration}',
            number: true,
            onSave: (days) => onSave(
              (e) => e.setDuration(t.id, int.tryParse(days) ?? t.duration),
            ),
          ),
        ProjectCard(
          spacing: DesignSpace.item,
          children: [
            ProjectFact(
              context.tr('project.ts.scheduled'),
              slot == null
                  ? '—'
                  : '${projectDay(context, slot.start)} – '
                        '${projectDay(context, slot.end)}',
              note: slot == null || plan.simple
                  ? null
                  : slot.critical
                  ? context.tr('project.ts.critical')
                  : context.plural('project.ts.float', slot.float),
            ),
            if (!mayEdit)
              ProjectFact(
                context.tr('project.ts.duration'),
                context.plural('project.wp.days', t.duration),
              ),
            ProjectFact(
              context.tr('project.ts.effort'),
              (t.effort ?? 0) == 0
                  ? '—'
                  : context.tr(
                      'project.ts.hours',
                      namedArgs: {'n': _plain(t.effort!)},
                    ),
            ),
            if (d != null) ...[
              ProjectFact(
                context.tr('project.deliverable'),
                d.name,
                child: InkWell(
                  onTap: () => onLeave(
                    (page, ref) => showDeliverable(page, ref, p.id, d.id),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Text(
                      d.name,
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w600,
                        color: context.lavender,
                      ),
                    ),
                  ),
                ),
              ),
              d.accepted
                  ? ProjectFact(
                      context.tr('project.ts.accepted_by'),
                      p.nameOf(d.acceptedBy),
                    )
                  : ProjectFact(
                      context.tr('project.ts.reviewer'),
                      p.confirmersOf(d).map(p.nameOf).join(', '),
                    ),
            ],
          ],
        ),
        if (t.deps.isNotEmpty || mayEdit)
          TmsFormSection(
            label: context.tr('project.ts.waits_for'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: DesignSpace.item,
              children: [
                if (t.deps.isNotEmpty)
                  DesignSection(
                    children: [
                      for (final link in t.deps)
                        if (plan.task(link.id) case final before?)
                          _WaitRow(
                            task: before,
                            onOpen: () => onOpen(before.id),
                            onUnlink: !mayEdit
                                ? null
                                : () => onSave(
                                    (e) => e.unlinkTask(t.id, before.id),
                                  ),
                          ),
                    ],
                  ),
                if (mayEdit && plan.tasks.length > 1)
                  ProjectAdd(
                    context.tr('project.ts.add_dep'),
                    onWaitFor,
                    icon: TmsIcons.link,
                  ),
              ],
            ),
          ),
        if (t.earlyStart case final early?)
          DesignLabel(
            context.tr(
              'project.ts.early_note',
              namedArgs: {
                'name': p.firstName(early.by),
                'reason': early.reason,
              },
            ),
          ),
        if (held && waits.isNotEmpty)
          ProjectNote(
            context.tr(
              'project.ts.held',
              namedArgs: {
                'name': waits.first.title,
                'who': p.firstName(waits.first.owner),
              },
            ),
            icon: TmsIcons.timer,
            actions: [
              if (p.can.manage && !plan.closed)
                KitMiniButton(
                  context.tr('project.ts.start_early'),
                  onPressed: () =>
                      showEarlyForm(context, ref, p, t, PlanTaskState.doing),
                ),
            ],
          ),
        if (t.blocker case final b? when t.state == PlanTaskState.blocked)
          ProjectNote(
            context.tr(
              'project.ts.blocker_line',
              namedArgs: {
                'help': b.help.isEmpty ? '—' : b.help,
                'who': p.nameOf(b.owner),
                'date': projectDay(context, b.check),
              },
            ),
            title: '${context.tr('project.work.blocked')}: ${b.reason}',
            color: DesignColor.red,
            icon: TmsIcons.blocked,
          ),
        if (plan.closed && t.open)
          DesignLabel(context.tr('project.ts.closed_note')),
        if (p.mayMove(t)) ..._moves(context, ref, p, t, held: held),
        DesignButton(
          context.tr('project.ts.open_task'),
          icon: TmsIcons.openExternal,
          secondary: true,
          onPressed: () => openPlanTask(context, ref, p, t),
        ),
      ],
    );
  }

  List<Widget> _moves(
    BuildContext context,
    WidgetRef ref,
    ProjectDetail p,
    PlanTask t, {
    required bool held,
  }) {
    void move(PlanTaskState to) => moveProjectTask(context, ref, p, t, to);
    return [
      if (t.state == PlanTaskState.done)
        DesignButton(
          context.tr('project.reopen'),
          icon: TmsIcons.undo,
          secondary: true,
          onPressed: () => move(PlanTaskState.doing),
        )
      else if (t.state != PlanTaskState.cancelled)
        DesignButton(
          context.tr('project.mark_done'),
          icon: TmsIcons.check,
          onPressed: p.plan.startBlocked(t, PlanTaskState.done)
              ? null
              : () => onLeave(
                  (page, ref) =>
                      moveProjectTask(page, ref, p, t, PlanTaskState.done),
                ),
        ),
      if (t.state == PlanTaskState.todo)
        DesignButton(
          context.tr('project.ts.start'),
          icon: TmsIcons.playOutline,
          secondary: true,
          onPressed: held ? null : () => move(PlanTaskState.doing),
        ),
      if (t.state == PlanTaskState.todo || t.state == PlanTaskState.doing)
        DesignButton(
          context.tr('project.ts.im_blocked'),
          icon: TmsIcons.blocked,
          secondary: true,
          onPressed: () => showBlockForm(context, ref, p, t),
        ),
      if (t.state == PlanTaskState.blocked)
        DesignButton(
          context.tr('project.ts.unblock'),
          icon: TmsIcons.checkCircle,
          secondary: true,
          onPressed: held ? null : () => move(PlanTaskState.doing),
        ),
    ];
  }
}
