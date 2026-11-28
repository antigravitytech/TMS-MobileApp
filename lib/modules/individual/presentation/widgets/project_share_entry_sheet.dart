part of 'project_sharing_sheet.dart';

Future<void> _showInvite(
  BuildContext context,
  ProjectAccessKey key,
  String email,
) => designSheet<void>(
  context,
  title: context.tr('individual.sharing.invite_client'),
  builder: (_) => _InviteClient(accessKey: key, initialEmail: email),
);

class _InviteClient extends ConsumerStatefulWidget {
  const _InviteClient({required this.accessKey, required this.initialEmail});
  final ProjectAccessKey accessKey;
  final String initialEmail;

  @override
  ConsumerState<_InviteClient> createState() => _InviteClientState();
}

class _InviteClientState extends ConsumerState<_InviteClient> {
  late String email = widget.initialEmail;
  ShareLevel level = ShareLevel.view;
  Set<ClientPermission> permissions = {ClientPermission.progress};

  @override
  Widget build(BuildContext context) {
    final provider = projectSharingProvider(widget.accessKey);
    final state = ref.watch(provider).value;
    final editable = state?.canManage == true && state?.saving == false;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        DesignField(
          label: context.tr('individual.sharing.client_email'),
          initialValue: email,
          keyboardType: TextInputType.emailAddress,
          onChanged: (value) => email = value,
        ),
        _AccessLevelPicker(
          label: context.tr('individual.sharing.access_level'),
          level: level,
          allowNone: false,
          onChanged: editable ? (value) => setState(() => level = value) : null,
        ),
        _PermissionChoices(
          permissions: permissions,
          onChanged: editable
              ? (value) => setState(() => permissions = value)
              : null,
        ),
        DesignButton(
          context.tr('individual.sharing.send_invite'),
          onPressed: editable
              ? () => _sharingAction(
                  context,
                  () => ref
                      .read(provider.notifier)
                      .invite(email, level, permissions),
                  success: 'individual.sharing.invited',
                  close: true,
                )
              : null,
        ),
      ],
    );
  }
}

Future<void> _showEntry(
  BuildContext context,
  ProjectAccessKey key,
  String entryId,
) => designSheet<void>(
  context,
  title: context.tr('individual.sharing.person_access'),
  builder: (_) => _EditAccessEntry(accessKey: key, entryId: entryId),
);

class _EditAccessEntry extends ConsumerStatefulWidget {
  const _EditAccessEntry({required this.accessKey, required this.entryId});
  final ProjectAccessKey accessKey;
  final String entryId;

  @override
  ConsumerState<_EditAccessEntry> createState() => _EditAccessEntryState();
}

class _EditAccessEntryState extends ConsumerState<_EditAccessEntry> {
  Set<ClientPermission>? draft;

  @override
  Widget build(BuildContext context) {
    final provider = projectSharingProvider(widget.accessKey);
    final state = ref.watch(provider).value;
    final entry = state?.access.entries
        .where((entry) => entry.id == widget.entryId)
        .firstOrNull;
    if (state == null || entry == null) {
      return DesignLabel(context.tr('individual.sharing.access_unavailable'));
    }
    final controller = ref.read(provider.notifier);
    final editable = state.canManage && !state.saving;
    final permissions = draft ?? entry.permissions;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        DesignTitle(entry.name),
        if (entry.name != entry.email) DesignLabel(entry.email),
        _AccessLevelPicker(
          label: context.tr('individual.sharing.access_level'),
          level: entry.level,
          onChanged: editable
              ? (level) => _sharingAction(
                  context,
                  () => controller.setLevel(entry, level),
                )
              : null,
        ),
        if (entry.isClient)
          _PermissionChoices(
            permissions: permissions,
            onChanged: editable
                ? (value) => setState(() => draft = value)
                : null,
          ),
        if (draft != null)
          DesignButton(
            context.tr('common.save'),
            onPressed: editable
                ? () => _sharingAction(context, () async {
                    await controller.setPermissions(entry, permissions);
                    if (mounted) setState(() => draft = null);
                  })
                : null,
          ),
        if (state.canManage && entry.pending)
          DesignButton(
            context.tr('individual.sharing.resend_invite'),
            secondary: true,
            onPressed: editable
                ? () => _sharingAction(
                    context,
                    () => controller.resend(entry),
                    success: 'individual.sharing.resent',
                  )
                : null,
          ),
        if (state.canManage)
          DesignButton(
            context.tr('individual.sharing.remove_access'),
            color: DesignColor.rose,
            onPressed: editable
                ? () => _confirmRemoval(controller, entry)
                : null,
          ),
      ],
    );
  }

  Future<void> _confirmRemoval(
    ProjectSharingController controller,
    ProjectAccessEntry entry,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text(dialog.tr('individual.sharing.remove_access')),
        content: Text(
          dialog.tr(
            'individual.sharing.remove_prompt',
            namedArgs: {'name': entry.name},
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: Text(dialog.tr('workspaces.cancel')),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: Text(dialog.tr('workspaces.remove')),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) {
      await _sharingAction(
        context,
        () => controller.remove(entry),
        close: true,
      );
    }
  }
}

class _PermissionChoices extends StatelessWidget {
  const _PermissionChoices({required this.permissions, this.onChanged});
  final Set<ClientPermission> permissions;
  final ValueChanged<Set<ClientPermission>>? onChanged;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: 8,
    children: [
      DesignLabel(context.tr('individual.client_sees')),
      Wrap(
        spacing: 8,
        children: [
          for (final permission in ClientPermission.values)
            FilterChip(
              label: Text(
                context.tr(
                  'individual.sees.${permission == ClientPermission.comment ? 'comments' : permission.name}',
                ),
              ),
              selected: permissions.contains(permission),
              onSelected: onChanged == null
                  ? null
                  : (selected) {
                      final updated = {...permissions};
                      if (selected) {
                        updated.add(permission);
                      } else {
                        updated.remove(permission);
                      }
                      onChanged!(updated);
                    },
            ),
        ],
      ),
    ],
  );
}
