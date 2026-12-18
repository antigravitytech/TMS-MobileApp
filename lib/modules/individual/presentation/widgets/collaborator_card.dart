part of '../collaborators_screen.dart';

/// One person, as the web's card shows them: who they are, their role and
/// level, Chat and Assign task once they've joined, and what's shared with
/// them. A client's card also has "What they see".
class _CollaboratorCard extends ConsumerStatefulWidget {
  const _CollaboratorCard({
    super.key,
    required this.workspaceId,
    required this.person,
  });
  final String workspaceId;
  final Collaborator person;

  @override
  ConsumerState<_CollaboratorCard> createState() => _CollaboratorCardState();
}

class _CollaboratorCardState extends ConsumerState<_CollaboratorCard> {
  var _sees = false, _opening = false;

  CollaboratorsController get _people =>
      ref.read(collaboratorsProvider(widget.workspaceId).notifier);

  Future<void> _chat() async {
    if (_opening) return;
    setState(() => _opening = true);
    final opened = await _collabAction(
      context,
      () => _people.chat(widget.person),
    );
    if (!mounted) return;
    setState(() => _opening = false);
    if (opened) TmsRoute.conversation.open(context);
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.person;
    final joined = p.user != null && !p.pending;
    final tint = p.isClient ? DesignColor.teal : DesignColor.purple;
    final sees = p.isClient && _sees;
    return DesignCard(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 12,
              children: [
                p.user == null
                    ? CircleAvatar(
                        radius: 24,
                        backgroundColor: context.raised,
                        child: Icon(TmsIcons.email, color: context.muted),
                      )
                    : TmsAvatar(
                        name: p.name,
                        initials: _initials(p.name),
                        photo: p.user?.photo,
                        size: 48,
                        color: tint,
                      ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 2,
                    children: [
                      Text(
                        p.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        p.user == null
                            ? context.tr('individual.collaborators.not_joined')
                            : p.email,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 12, color: context.muted),
                      ),
                      const SizedBox(height: 4),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          TmsChip(
                            label: context.tr(
                              'individual.collaborators.invite.${p.isClient ? 'client' : 'member'}',
                            ),
                            icon: p.isClient ? TmsIcons.work : TmsIcons.people,
                            color: tint,
                            compact: true,
                          ),
                          if (p.pending)
                            TmsChip(
                              label: context.tr('individual.sharing.pending'),
                              color: DesignColor.amber,
                              compact: true,
                            )
                          else if (!p.isClient)
                            TmsChip(
                              label: _levelText(context, p.topLevel),
                              icon: _levelIcon(p.topLevel),
                              compact: true,
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
            child: Tooltip(
              message: joined
                  ? ''
                  : context.tr('individual.collaborators.card.not_yet'),
              child: Row(
                spacing: 8,
                children: [
                  Expanded(
                    child: DesignButton(
                      context.tr('individual.collaborators.card.chat'),
                      icon: TmsIcons.chat,
                      secondary: true,
                      busy: _opening,
                      onPressed: joined ? _chat : null,
                    ),
                  ),
                  Expanded(
                    child: DesignButton(
                      context.tr('individual.collaborators.card.assign'),
                      icon: TmsIcons.taskAdd,
                      onPressed: joined
                          ? () => _showAssign(context, widget.workspaceId, p)
                          : null,
                    ),
                  ),
                ],
              ),
            ),
          ),
          Divider(height: 1, color: context.outline),
          if (p.isClient)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
              child: Row(
                spacing: 6,
                children: [
                  for (final tab in [false, true])
                    TmsChip(
                      label: context.tr(
                        'individual.collaborators.card.${tab ? 'sees' : 'access'}',
                      ),
                      compact: true,
                      selected: _sees == tab,
                      onTap: () => setState(() => _sees = tab),
                    ),
                ],
              ),
            ),
          if (sees)
            _ClientSees(
              person: p,
              onChanged: (perms) => _collabAction(
                context,
                () => _people.setPermissions(p, perms),
              ),
            )
          else
            for (final access in p.access)
              _AccessRow(
                key: ValueKey(access.entryId),
                access: access,
                client: p.isClient,
                onOpen: () =>
                    showShareAccess(context, widget.workspaceId, access.item),
                onLevel: (level) => _collabAction(
                  context,
                  () => _people.setLevel(access, level),
                ),
                onRemove: () => _remove(access),
              ),
          const SizedBox(height: 6),
        ],
      ),
    );
  }

  Future<void> _remove(CollaboratorAccess access) async {
    final ok = await showTmsConfirmDialog(
      context,
      title: context.tr('individual.sharing.remove_access'),
      message: context.tr(
        'individual.collaborators.remove_prompt',
        namedArgs: {'name': widget.person.name, 'item': access.item.name},
      ),
      confirmLabel: context.tr('workspaces.remove'),
      icon: TmsIcons.delete,
      destructive: true,
    );
    if (!ok || !mounted) return;
    await _collabAction(
      context,
      () => _people.remove(access),
      success: context.tr('individual.collaborators.removed'),
    );
  }
}

String _initials(String name) {
  final parts = name.split(RegExp(r'[\s@.]+')).where((p) => p.isNotEmpty);
  return parts.take(2).map((p) => p[0].toUpperCase()).join();
}

String _levelText(BuildContext context, ShareLevel level) =>
    context.tr('individual.sharing.levels.${level.name}');

IconData _levelIcon(ShareLevel level) => switch (level) {
  ShareLevel.edit => TmsIcons.edit,
  ShareLevel.comment => TmsIcons.comment,
  _ => TmsIcons.visibility,
};

/// A project or task shared with someone: open its sharing, change the
/// level (not for clients) or take access away.
class _AccessRow extends StatelessWidget {
  const _AccessRow({
    super.key,
    required this.access,
    required this.client,
    required this.onOpen,
    required this.onLevel,
    required this.onRemove,
  });
  final CollaboratorAccess access;
  final bool client;
  final VoidCallback onOpen, onRemove;
  final ValueChanged<ShareLevel> onLevel;

  @override
  Widget build(BuildContext context) {
    final project = access.item.type == ShareTarget.project;
    return Padding(
      padding: const EdgeInsets.only(left: 14, right: 4),
      child: Row(
        spacing: 8,
        children: [
          Icon(
            project ? TmsIcons.folder : TmsIcons.checkSquare,
            size: 16,
            color: project ? DesignColor.purple : DesignColor.green,
          ),
          Expanded(
            child: InkWell(
              onTap: onOpen,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Text(
                  access.item.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 13),
                ),
              ),
            ),
          ),
          if (!client)
            PopupMenuButton<ShareLevel>(
              tooltip: context.tr('individual.sharing.access_level'),
              initialValue: access.level,
              onSelected: (level) {
                if (level != access.level) onLevel(level);
              },
              itemBuilder: (menu) => [
                for (final level in ShareLevel.values.skip(1))
                  PopupMenuItem(
                    value: level,
                    child: Text(_levelText(menu, level)),
                  ),
              ],
              child: TmsChip(
                label: _levelText(context, access.level),
                trailingIcon: TmsIcons.chevronDown,
                compact: true,
              ),
            ),
          IconButton(
            tooltip: context.tr('individual.sharing.remove_access'),
            visualDensity: VisualDensity.compact,
            icon: Icon(TmsIcons.close, size: 16, color: context.muted),
            onPressed: onRemove,
          ),
        ],
      ),
    );
  }
}

/// What a client sees across everything shared with them.
class _ClientSees extends StatelessWidget {
  const _ClientSees({required this.person, required this.onChanged});
  final Collaborator person;
  final ValueChanged<Set<ClientPermission>> onChanged;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 4, 4, 0),
    child: Column(
      children: [
        for (final k in ClientPermission.values)
          _PermissionSwitch(
            permission: k,
            on: person.permissions.contains(k),
            onChanged: (on) => onChanged(
              on
                  ? {...person.permissions, k}
                  : ({...person.permissions}..remove(k)),
            ),
          ),
      ],
    ),
  );
}
