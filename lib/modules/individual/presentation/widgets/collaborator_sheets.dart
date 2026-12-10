part of '../collaborators_screen.dart';

/// "What do you want to share?": my projects and tasks, searchable; the
/// picked one opens its Share sheet.
Future<void> _pickShare(BuildContext context, String workspaceId) async {
  final item = await designSheet<ShareItem>(
    context,
    title: context.tr('individual.collaborators.pick.title'),
    builder: (_) => _SharePicker(workspaceId: workspaceId),
  );
  if (item != null && context.mounted) {
    await showShareAccess(context, workspaceId, item);
  }
}

class _SharePicker extends ConsumerStatefulWidget {
  const _SharePicker({required this.workspaceId});
  final String workspaceId;

  @override
  ConsumerState<_SharePicker> createState() => _SharePickerState();
}

class _SharePickerState extends ConsumerState<_SharePicker> {
  var _query = '';

  @override
  Widget build(BuildContext context) {
    final projects = ref.watch(sharingProjectsProvider(widget.workspaceId));
    final tasks = ref.watch(shareTasksProvider(widget.workspaceId));
    final q = _query.trim().toLowerCase();
    final items = [
      for (final p in projects.value ?? const <ShareProject>[])
        (type: ShareTarget.project, id: p.id, name: p.name),
      for (final t in tasks.value ?? const <ShareProject>[])
        (type: ShareTarget.task, id: t.id, name: t.name),
    ].where((i) => q.isEmpty || i.name.toLowerCase().contains(q)).toList();
    final error = projects.error ?? tasks.error;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: DesignSpace.item,
      children: [
        DesignLabel(context.tr('individual.collaborators.pick.hint')),
        _SearchField(
          hint: context.tr('individual.collaborators.pick.search'),
          onChanged: (v) => setState(() => _query = v),
        ),
        if (error != null) ...[
          DesignLabel(_collabError(context, error)),
          DesignButton(
            context.tr('workspaces.try_again'),
            onPressed: () => ref
              ..invalidate(sharingProjectsProvider(widget.workspaceId))
              ..invalidate(shareTasksProvider(widget.workspaceId)),
          ),
        ] else if (projects.isLoading || tasks.isLoading)
          const Center(child: CircularProgressIndicator())
        else if (items.isEmpty)
          DesignLabel(context.tr('individual.collaborators.pick.none'))
        else
          for (final item in items)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(
                item.type == ShareTarget.project
                    ? TmsIcons.folder
                    : TmsIcons.checkSquare,
                color: item.type == ShareTarget.project
                    ? DesignColor.purple
                    : DesignColor.green,
              ),
              title: Text(item.name),
              subtitle: Text(
                context.tr('individual.collaborators.pick.${item.type.name}'),
              ),
              trailing: const Icon(TmsIcons.chevronNext),
              onTap: () => Navigator.pop(context, item),
            ),
      ],
    );
  }
}

/// Assign task: a title and due date for someone who has joined, on the
/// first project shared with them.
Future<void> _showAssign(
  BuildContext context,
  String workspaceId,
  Collaborator person,
) => designSheet<void>(
  context,
  title: context.tr(
    'individual.collaborators.assign.title',
    namedArgs: {'name': person.name},
  ),
  builder: (_) => _AssignTask(workspaceId: workspaceId, person: person),
);

class _AssignTask extends ConsumerStatefulWidget {
  const _AssignTask({required this.workspaceId, required this.person});
  final String workspaceId;
  final Collaborator person;

  @override
  ConsumerState<_AssignTask> createState() => _AssignTaskState();
}

class _AssignTaskState extends ConsumerState<_AssignTask> {
  final _title = TextEditingController();
  late var _due = DateUtils.dateOnly(
    DateTime.now(),
  ).add(const Duration(days: 7));
  var _busy = false;

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  Future<void> _pickDue() async {
    final today = DateUtils.dateOnly(DateTime.now());
    final picked = await showDatePicker(
      context: context,
      initialDate: _due,
      firstDate: today,
      lastDate: today.add(const Duration(days: 730)),
    );
    if (picked != null) setState(() => _due = picked);
  }

  Future<void> _assign() async {
    setState(() => _busy = true);
    final ok = await _collabAction(
      context,
      () => ref
          .read(collaboratorsProvider(widget.workspaceId).notifier)
          .assign(widget.person, _title.text, _due),
      success: context.tr(
        'individual.collaborators.assign.done',
        namedArgs: {'name': widget.person.name},
      ),
    );
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final project = widget.person.access
        .where((a) => a.item.type == ShareTarget.project)
        .firstOrNull;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: DesignSpace.field,
      children: [
        TmsTextField(
          label: context.tr('individual.collaborators.assign.task'),
          controller: _title,
          autofocus: true,
          textInputAction: TextInputAction.done,
          onChanged: (_) => setState(() {}),
        ),
        TmsFormSection(
          label: context.tr('individual.collaborators.assign.due'),
          child: TmsPickerBox(
            icon: TmsIcons.calendar,
            text: DateFormat.yMMMEd(context.locale.toString()).format(_due),
            onTap: _pickDue,
          ),
        ),
        if (project != null)
          DesignLabel(
            context.tr(
              'individual.collaborators.assign.on_project',
              namedArgs: {'project': project.item.name},
            ),
          ),
        TmsButton(
          label: context.tr('individual.collaborators.card.assign'),
          busy: _busy,
          onPressed: _title.text.trim().isEmpty ? null : _assign,
        ),
      ],
    );
  }
}

/// One thing a client may see, as a switch; [hint] adds what it covers.
class _PermissionSwitch extends StatelessWidget {
  const _PermissionSwitch({
    required this.permission,
    required this.on,
    required this.onChanged,
    this.hint = false,
  });
  final ClientPermission permission;
  final bool on, hint;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => SwitchListTile(
    dense: true,
    value: on,
    onChanged: onChanged,
    contentPadding: const EdgeInsets.symmetric(horizontal: 10),
    title: Text(
      context.tr('individual.collaborators.client.${permission.name}'),
      style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w500),
    ),
    subtitle: hint
        ? Text(
            context.tr(
              'individual.collaborators.client.${permission.name}_hint',
            ),
            style: TextStyle(fontSize: 11.5, color: context.muted),
          )
        : null,
  );
}
