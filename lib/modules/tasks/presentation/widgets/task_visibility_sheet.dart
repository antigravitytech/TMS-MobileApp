part of '../task_detail_screen.dart';

/// The web's visibility dialog: public, or confidential and also seen by
/// the people picked. The assignee, assigner and approver always see it.
Future<void> _editVisibility(BuildContext context, TaskItem task) =>
    designSheet<void>(
      context,
      title: context.tr('tasks.visibility_sheet.title'),
      builder: (_) => _VisibilityForm(task),
    );

class _VisibilityForm extends ConsumerStatefulWidget {
  const _VisibilityForm(this.task);
  final TaskItem task;

  @override
  ConsumerState<_VisibilityForm> createState() => _VisibilityFormState();
}

class _VisibilityFormState extends ConsumerState<_VisibilityForm> {
  late bool confidential = widget.task.confidential;
  Set<String>? viewers;
  bool saving = false;

  Set<String> get _always => {
    ?widget.task.assignee?.id,
    ?widget.task.assigner?.id,
    ?widget.task.approver?.id,
  };

  Future<void> _save() async {
    setState(() => saving = true);
    try {
      await ref
          .read(openedTaskProvider.notifier)
          .setVisibility(
            confidential: confidential,
            viewers: [
              for (final id in viewers ?? const <String>{})
                if (!_always.contains(id)) id,
            ],
          );
      if (!mounted) return;
      designToast(context, context.tr('tasks.visibility_sheet.saved'));
      Navigator.pop(context);
    } catch (error) {
      if (!mounted) return;
      setState(() => saving = false);
      designToast(context, taskErrorMessage(context, error));
    }
  }

  Widget _option(bool value, IconData icon, String key) => DesignTile(
    title: context.tr('tasks.visibility_sheet.$key'),
    subtitle: context.tr('tasks.visibility_sheet.${key}_hint'),
    icon: icon,
    color: confidential == value ? DesignColor.purple : null,
    trailing: confidential == value
        ? Icon(TmsIcons.check, color: context.lavender, size: 18)
        : null,
    onTap: saving ? null : () => setState(() => confidential = value),
  );

  @override
  Widget build(BuildContext context) {
    final detail = ref.watch(taskDetailProvider(widget.task)).value;
    viewers ??= detail == null
        ? null
        : {for (final p in detail.visibleTo) p.id};
    final options = ref.watch(taskOptionsProvider).value;
    final people = <TmsMember>[
      for (final p in [?options?.me, ...?options?.people])
        if (p.id.isNotEmpty && !_always.contains(p.id))
          (id: p.id, name: p.name, detail: '', photo: p.photo),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: DesignSpace.section,
      children: [
        DesignSection(
          children: [
            _option(false, TmsIcons.globe, 'public'),
            _option(true, TmsIcons.lock, 'confidential'),
          ],
        ),
        if (confidential)
          TmsFormSection(
            label: context.tr('tasks.visibility_sheet.also_see'),
            helper: context.tr('tasks.visibility_sheet.always'),
            child: TmsMemberPicker(
              title: context.tr('tasks.visibility_sheet.also_see'),
              people: people,
              selected: viewers ?? const {},
              placeholder: context.tr('tasks.visibility_sheet.add_people'),
              enabled: !saving && options != null,
              onChanged: (ids) => setState(() => viewers = ids),
            ),
          ),
        TmsButton(
          label: context.tr('tasks.visibility_sheet.save'),
          busy: saving,
          onPressed: _save,
        ),
      ],
    );
  }
}
