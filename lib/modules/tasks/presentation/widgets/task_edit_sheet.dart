part of '../task_detail_screen.dart';

/// Edit details: the title, description and priority, saved with
/// `update-task`. The target date moves through its own action, because the
/// server asks for a reason.
Future<void> _editTask(BuildContext context, TaskItem task) =>
    designSheet<void>(
      context,
      title: context.tr('tasks.actions.edit_title'),
      builder: (_) => _TaskEditForm(task),
    );

class _TaskEditForm extends ConsumerStatefulWidget {
  const _TaskEditForm(this.task);
  final TaskItem task;

  @override
  ConsumerState<_TaskEditForm> createState() => _TaskEditFormState();
}

class _TaskEditFormState extends ConsumerState<_TaskEditForm> {
  late final title = TextEditingController(text: widget.task.title);
  late final description = TextEditingController(text: widget.task.description);
  late var priority = widget.task.priority;
  String? titleError;
  bool saving = false;

  @override
  void dispose() {
    title.dispose();
    description.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final task = widget.task;
    final name = title.text.trim();
    if (name.isEmpty) {
      setState(() => titleError = context.tr('tasks.actions.title_needed'));
      return;
    }
    final text = description.text.trim();
    final changed = (
      name == task.title ? null : name,
      text == task.description.trim() ? null : text,
      priority == task.priority ? null : priority,
    );
    if (changed == (null, null, null)) {
      Navigator.pop(context);
      return;
    }
    setState(() => saving = true);
    try {
      await ref
          .read(openedTaskProvider.notifier)
          .edit(
            title: changed.$1,
            description: changed.$2,
            priority: changed.$3,
          );
      if (!mounted) return;
      designToast(context, context.tr('tasks.actions.saved'));
      Navigator.pop(context);
    } catch (error) {
      if (!mounted) return;
      setState(() => saving = false);
      designToast(context, taskErrorMessage(context, error));
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: DesignSpace.section,
    children: [
      TmsTextField(
        label: context.tr('tasks.actions.title'),
        controller: title,
        enabled: !saving,
        errorText: titleError,
        onChanged: (_) {
          if (titleError != null) setState(() => titleError = null);
        },
      ),
      TmsTextField(
        label: context.tr('tasks.actions.description'),
        hint: context.tr('tasks.actions.description_hint'),
        controller: description,
        enabled: !saving,
        minLines: 3,
        maxLines: 8,
      ),
      TmsFormSection(
        label: context.tr('tasks.actions.priority'),
        child: Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final p in TaskPriority.values)
              TmsChip(
                label: taskPriorityText(context, p),
                selected: p == priority,
                onTap: saving ? null : () => setState(() => priority = p),
              ),
          ],
        ),
      ),
      TmsButton(
        label: context.tr('tasks.actions.save'),
        busy: saving,
        onPressed: _save,
      ),
    ],
  );
}
