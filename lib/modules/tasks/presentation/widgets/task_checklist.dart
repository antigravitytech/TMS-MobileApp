part of '../task_detail_screen.dart';

/// The Details tab's checklist, as on the web: tick, add and remove items.
/// Anyone who can see the task can tick; adding and removing need edit
/// rights. Watchers are listed under it.
class _ChecklistSection extends ConsumerStatefulWidget {
  const _ChecklistSection(this.task);
  final TaskItem task;

  @override
  ConsumerState<_ChecklistSection> createState() => _ChecklistSectionState();
}

class _ChecklistSectionState extends ConsumerState<_ChecklistSection> {
  final draft = TextEditingController();
  bool adding = false;

  @override
  void dispose() {
    draft.dispose();
    super.dispose();
  }

  TaskDetailNotifier get _notifier =>
      ref.read(taskDetailProvider(widget.task).notifier);

  Future<void> _run(Future<void> Function() action) async {
    try {
      await action();
    } catch (error) {
      if (mounted) designToast(context, taskErrorMessage(context, error));
    }
  }

  Future<void> _add() async {
    final text = draft.text.trim();
    if (text.isEmpty || adding) return;
    setState(() => adding = true);
    await _run(() async {
      await _notifier.add(text);
      draft.clear();
    });
    if (mounted) setState(() => adding = false);
  }

  Future<void> _remove(TaskChecklistItem item) async {
    final sure = await showTmsConfirmDialog(
      context,
      title: context.tr('tasks.checklist.remove_title'),
      message: item.text,
      confirmLabel: context.tr('tasks.checklist.remove'),
      icon: TmsIcons.delete,
      destructive: true,
    );
    if (sure && mounted) await _run(() => _notifier.remove(item));
  }

  @override
  Widget build(BuildContext context) {
    final task = widget.task;
    final detail = ref.watch(taskDetailProvider(task));
    final canTick = task.permissions.canToggleChecklist;
    final canEdit = task.permissions.canEdit;
    return switch (detail) {
      AsyncData(value: final d) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: DesignSpace.label,
        children: [
          Row(
            children: [
              Expanded(child: DesignLabel(context.tr('tasks.checklist.title'))),
              if (d.checklist.isNotEmpty)
                Text(
                  context.tr(
                    'tasks.checklist.count',
                    namedArgs: {
                      'done': '${d.checked}',
                      'total': '${d.checklist.length}',
                    },
                  ),
                  style: TextStyle(fontSize: 12, color: context.muted),
                ),
            ],
          ),
          if (d.checklist.isEmpty && !canEdit)
            Text(
              context.tr('tasks.checklist.empty'),
              style: TextStyle(color: context.muted, fontSize: 13),
            ),
          for (final item in d.checklist)
            Row(
              spacing: 8,
              children: [
                KitTick(
                  on: item.done,
                  size: 24,
                  tapTarget: 36,
                  label: context.tr(
                    'tasks.checklist.toggle',
                    namedArgs: {'text': item.text},
                  ),
                  onTap: canTick
                      ? () => _run(() => _notifier.toggle(item))
                      : null,
                ),
                Expanded(
                  child: Text(
                    item.text,
                    style: TextStyle(
                      fontSize: 14,
                      color: item.done ? context.muted : null,
                      decoration: item.done ? TextDecoration.lineThrough : null,
                    ),
                  ),
                ),
                if (canEdit)
                  TmsIconAction(
                    icon: TmsIcons.close,
                    tooltip: context.tr('tasks.checklist.remove'),
                    onTap: () => _remove(item),
                  ),
              ],
            ),
          if (canEdit)
            Row(
              spacing: 8,
              children: [
                Expanded(
                  child: TmsTextField(
                    label: context.tr('tasks.checklist.add_hint'),
                    hideLabel: true,
                    textInputAction: TextInputAction.done,
                    hint: context.tr('tasks.checklist.add_hint'),
                    controller: draft,
                    enabled: !adding,
                    onSubmitted: (_) => _add(),
                  ),
                ),
                DesignButton(
                  context.tr('tasks.checklist.add'),
                  icon: TmsIcons.add,
                  secondary: true,
                  onPressed: adding ? null : _add,
                ),
              ],
            ),
          if (d.watchers.isNotEmpty) ...[
            const SizedBox(height: DesignSpace.label),
            Text(
              context.tr(
                'tasks.checklist.watching',
                namedArgs: {
                  'names': d.watchers.map((w) => w.firstName).join(', '),
                },
              ),
              style: TextStyle(fontSize: 12.5, color: context.muted),
            ),
          ],
        ],
      ),
      AsyncError() => TmsButton(
        label: context.tr('tasks.checklist.retry'),
        outlined: true,
        onPressed: () => ref.invalidate(taskDetailProvider(task)),
      ),
      _ => const Center(child: CircularProgressIndicator()),
    };
  }
}
