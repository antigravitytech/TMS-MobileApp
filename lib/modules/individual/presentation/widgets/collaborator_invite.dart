part of '../collaborators_screen.dart';

/// The web's Invite people: pick Team member or Client (skipped when
/// [role] is given), then emails, a project, and the level or what the
/// client sees.
Future<void> _openInvite(
  BuildContext context,
  String workspaceId, {
  CollaboratorRole? role,
}) => designSheet<void>(
  context,
  title: '',
  builder: (_) => _InviteSheet(workspaceId: workspaceId, initialRole: role),
);

/// Team member or Client, with what each means.
class _RoleCard extends StatelessWidget {
  const _RoleCard({required this.role, required this.onTap});
  final CollaboratorRole role;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final client = role == CollaboratorRole.client;
    final tint = client ? DesignColor.teal : DesignColor.purple;
    return DesignCard(
      onTap: onTap,
      color: Color.alphaBlend(tint.withValues(alpha: .10), context.panel),
      padding: const EdgeInsets.all(18),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 14,
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: tint.withValues(alpha: .16),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(client ? TmsIcons.work : TmsIcons.people, color: tint),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 2,
              children: [
                Text(
                  context.tr('individual.collaborators.invite.${role.name}'),
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  context.tr(
                    'individual.collaborators.invite.${role.name}_hint',
                  ),
                  style: TextStyle(fontSize: 12.5, color: context.muted),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _InviteSheet extends ConsumerStatefulWidget {
  const _InviteSheet({required this.workspaceId, this.initialRole});
  final String workspaceId;
  final CollaboratorRole? initialRole;

  @override
  ConsumerState<_InviteSheet> createState() => _InviteSheetState();
}

class _InviteSheetState extends ConsumerState<_InviteSheet> {
  late var _role = widget.initialRole;
  var _emails = const <String>[];
  var _typed = '', _message = '';
  String? _project;
  var _level = ShareLevel.edit;
  var _permissions = ClientPermission.values.toSet();
  var _busy = false;

  Future<void> _send(String? project) async {
    final role = _role!;
    setState(() => _busy = true);
    var sent = 0;
    final ok = await _collabAction(context, () async {
      sent = await ref
          .read(collaboratorsProvider(widget.workspaceId).notifier)
          .invite((
            role: role,
            emails: [..._emails, if (isInviteEmail(_typed)) _typed],
            projectId: project,
            level: _level,
            permissions: _permissions,
            message: _message,
          ));
    });
    if (!mounted) return;
    setState(() => _busy = false);
    if (!ok) return;
    designToast(
      context,
      context.plural(
        role == CollaboratorRole.client
            ? 'individual.collaborators.invite.sent_client'
            : 'individual.collaborators.invite.sent_member',
        sent,
      ),
    );
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final role = _role;
    final key = role?.name;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: DesignSpace.field,
      children: [
        Row(
          spacing: 6,
          children: [
            if (role != null && widget.initialRole == null)
              IconButton(
                tooltip: context.tr('individual.collaborators.invite.back'),
                onPressed: () => setState(() => _role = null),
                icon: const Icon(TmsIcons.chevronBack),
              ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 2,
                children: [
                  DesignTitle(
                    context.tr(
                      key == null
                          ? 'individual.collaborators.invite_people'
                          : 'individual.collaborators.invite.${key}_title',
                    ),
                  ),
                  DesignLabel(
                    context.tr(
                      'individual.collaborators.invite.${key ?? 'who'}_sub',
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        if (role == null)
          for (final r in CollaboratorRole.values)
            _RoleCard(role: r, onTap: () => setState(() => _role = r))
        else
          ..._form(context, role),
      ],
    );
  }

  List<Widget> _form(BuildContext context, CollaboratorRole role) {
    final projects = ref.watch(sharingProjectsProvider(widget.workspaceId));
    final list = projects.value ?? const <ShareProject>[];
    final picked = list.any((p) => p.id == _project)
        ? _project
        : list.firstOrNull?.id;
    return [
      InviteEmailField(
        label: context.tr('individual.collaborators.emails'),
        onChanged: (emails, typed) {
          _emails = emails;
          _typed = typed;
        },
      ),
      TmsFormSection(
        label: context.tr('individual.collaborators.invite.project'),
        child: switch (projects) {
          AsyncValue(hasValue: true) when list.isEmpty => DesignLabel(
            context.tr('individual.collaborators.invite.no_projects'),
          ),
          AsyncValue(hasValue: true) => TmsChipRow(
            padding: 0,
            children: [
              for (final p in list)
                TmsChip(
                  label: p.name,
                  icon: TmsIcons.folder,
                  selected: p.id == picked,
                  onTap: () => setState(() => _project = p.id),
                ),
            ],
          ),
          AsyncValue(:final error?) => DesignLabel(
            _collabError(context, error),
          ),
          _ => const LinearProgressIndicator(),
        },
      ),
      if (role == CollaboratorRole.member)
        TmsFormSection(
          label: context.tr('individual.collaborators.invite.can_do'),
          child: Column(
            spacing: 8,
            children: [
              for (final level in ShareLevel.values.skip(1))
                _LevelOption(
                  level: level,
                  selected: level == _level,
                  onTap: () => setState(() => _level = level),
                ),
            ],
          ),
        )
      else
        TmsFormSection(
          label: context.tr('individual.collaborators.invite.client_sees'),
          helper: context.tr('individual.collaborators.invite.client_note'),
          child: Column(
            children: [
              for (final k in ClientPermission.values)
                _PermissionSwitch(
                  permission: k,
                  hint: true,
                  on: _permissions.contains(k),
                  onChanged: (on) => setState(
                    () => _permissions = on
                        ? {..._permissions, k}
                        : ({..._permissions}..remove(k)),
                  ),
                ),
            ],
          ),
        ),
      TmsTextField(
        label: context.tr('individual.collaborators.message'),
        hint: context.tr('individual.collaborators.message_hint'),
        minLines: 2,
        maxLines: 4,
        onChanged: (v) => _message = v,
      ),
      Row(
        spacing: 8,
        children: [
          Expanded(
            child: DesignButton(
              context.tr('workspaces.cancel'),
              secondary: true,
              onPressed: () => Navigator.pop(context),
            ),
          ),
          Expanded(
            child: DesignButton(
              context.tr(
                role == CollaboratorRole.client
                    ? 'individual.collaborators.invite.send_client'
                    : 'individual.sharing.send_invite',
              ),
              busy: _busy,
              onPressed: list.isEmpty ? null : () => _send(picked),
            ),
          ),
        ],
      ),
    ];
  }
}

/// Can view, Can comment or Can edit, with what each allows.
class _LevelOption extends StatelessWidget {
  const _LevelOption({
    required this.level,
    required this.selected,
    required this.onTap,
  });
  final ShareLevel level;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: selected
        ? DesignColor.purple.withValues(alpha: .12)
        : Colors.transparent,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(14),
      side: BorderSide(
        color: selected ? DesignColor.purple : context.outline,
        width: selected ? 1.5 : 1,
      ),
    ),
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          spacing: 12,
          children: [
            Icon(
              _levelIcon(level),
              size: 18,
              color: selected ? DesignColor.purple : context.muted,
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _levelText(context, level),
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(
                    context.tr(
                      'individual.collaborators.level_hints.${level.name}',
                    ),
                    style: TextStyle(fontSize: 11.5, color: context.muted),
                  ),
                ],
              ),
            ),
            if (selected)
              const Icon(TmsIcons.check, size: 16, color: DesignColor.purple),
          ],
        ),
      ),
    ),
  );
}
