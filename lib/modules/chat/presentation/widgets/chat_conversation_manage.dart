part of '../conversation_screen.dart';

/// The web's conversation menu and member list, at the end of the details
/// sheet: members of a group chat, mark unread, hide, report, block and
/// delete. Closes the sheet with `true` when the chat leaves my list.
class _ChatManageSection extends ConsumerWidget {
  const _ChatManageSection(this.row);
  final ChatRow row;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final manage = ref.read(chatManageProvider);
    final name = row.name.split(' ').first;
    Future<void> run(
      Future<void> Function() action,
      String toast, {
      bool gone = false,
    }) async {
      try {
        await action();
        if (!context.mounted) return;
        designToast(context, toast);
        if (gone) Navigator.pop(context, true);
      } catch (error) {
        if (context.mounted) {
          designToast(context, chatErrorMessage(context, error));
        }
      }
    }

    Future<void> block() async {
      if (row.blockedByMe) {
        return run(
          () => manage.unblock(row.peerId),
          context.tr('chat.manage.unblocked', namedArgs: {'name': name}),
        );
      }
      if (!await showTmsConfirmDialog(
            context,
            title: context.tr(
              'chat.manage.block_title',
              namedArgs: {'name': name},
            ),
            message: context.tr('chat.manage.block_body'),
            confirmLabel: context.tr('chat.manage.block'),
            icon: TmsIcons.blocked,
            destructive: true,
          ) ||
          !context.mounted) {
        return;
      }
      await run(
        () => manage.block(row.peerId),
        context.tr('chat.manage.blocked', namedArgs: {'name': name}),
      );
    }

    Future<void> delete() async {
      final group = row.kind == 'group';
      if (!await showTmsConfirmDialog(
            context,
            title: context.tr('chat.manage.delete_title'),
            message: context.tr(
              group ? 'chat.manage.leave_body' : 'chat.manage.delete_body',
            ),
            confirmLabel: context.tr(
              group ? 'chat.manage.leave' : 'chat.manage.delete',
            ),
            icon: TmsIcons.delete,
            destructive: true,
          ) ||
          !context.mounted) {
        return;
      }
      await run(
        () => manage.delete(row),
        context.tr('chat.manage.deleted'),
        gone: true,
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        if (row.kind == 'group') _ChatMembers(row.id),
        DesignSection(
          children: [
            if (row.lastMessageId.isNotEmpty)
              DesignTile(
                icon: TmsIcons.email,
                title: context.tr('chat.manage.mark_unread'),
                onTap: () => run(
                  () => manage.markUnread(row),
                  context.tr('chat.manage.marked_unread'),
                  gone: true,
                ),
              ),
            DesignTile(
              icon: TmsIcons.visibilityOff,
              title: context.tr('chat.manage.hide'),
              subtitle: context.tr('chat.manage.hide_body'),
              onTap: () => run(
                () => manage.hide(row),
                context.tr('chat.manage.hidden'),
                gone: true,
              ),
            ),
            DesignTile(
              icon: TmsIcons.flag,
              title: context.tr('chat.manage.report'),
              onTap: () => designSheet<void>(
                context,
                title: context.tr(
                  'chat.manage.report_title',
                  namedArgs: {'name': row.name},
                ),
                builder: (_) => _ChatReportForm(row),
              ),
            ),
            if (row.kind == 'dm' && row.peerId.isNotEmpty)
              DesignTile(
                icon: TmsIcons.blocked,
                title: context.tr(
                  row.blockedByMe ? 'chat.manage.unblock' : 'chat.manage.block',
                ),
                onTap: block,
              ),
            if (row.kind == 'dm' || row.kind == 'group')
              DesignTile(
                icon: TmsIcons.delete,
                color: DesignColor.red,
                title: context.tr(
                  row.kind == 'group'
                      ? 'chat.manage.leave'
                      : 'chat.manage.delete',
                ),
                onTap: delete,
              ),
          ],
        ),
      ],
    );
  }
}

/// A group chat's people, with add and, for a manager, remove.
class _ChatMembers extends ConsumerWidget {
  const _ChatMembers(this.id);
  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final manage = ref.read(chatManageProvider);
    Future<void> run(Future<void> Function() action, String toast) async {
      try {
        await action();
        if (context.mounted) designToast(context, toast);
      } catch (error) {
        if (context.mounted) {
          designToast(context, chatErrorMessage(context, error));
        }
      }
    }

    return switch (ref.watch(chatConversationInfoProvider(id))) {
      AsyncValue(value: final info?) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: [
          DesignTitle(
            context.plural('chat.manage.members', info.members.length),
          ),
          DesignSection(
            children: [
              for (final m in info.members)
                DesignTile(
                  leading: TmsAvatar(name: m.name, photo: m.photo),
                  title: m.name,
                  subtitle: m.title.isEmpty ? null : m.title,
                  trailing: info.canManage && m.id != info.me
                      ? TmsIconAction(
                          icon: TmsIcons.removePerson,
                          tooltip: context.tr(
                            'chat.manage.remove',
                            namedArgs: {'name': m.name},
                          ),
                          onTap: () => run(
                            () => manage.removeMember(id, m.id),
                            context.tr(
                              'chat.manage.removed',
                              namedArgs: {'name': m.name},
                            ),
                          ),
                        )
                      : null,
                ),
              DesignTile(
                icon: TmsIcons.addPerson,
                title: context.tr('chat.manage.add_people'),
                onTap: () async {
                  final picked = await showMemberPicker(
                    context,
                    exclude: {for (final m in info.members) m.id},
                  );
                  if (picked == null || picked.isEmpty || !context.mounted) {
                    return;
                  }
                  await run(
                    () => manage.addMembers(id, [for (final p in picked) p.id]),
                    context.plural('chat.manage.added', picked.length),
                  );
                },
              ),
            ],
          ),
        ],
      ),
      AsyncValue(:final error?) => DesignLabel(
        chatErrorMessage(context, error),
      ),
      _ => const LinearProgressIndicator(),
    };
  }
}

/// Why I'm reporting a chat, and an optional note. The person isn't told.
class _ChatReportForm extends ConsumerStatefulWidget {
  const _ChatReportForm(this.row);
  final ChatRow row;
  @override
  ConsumerState<_ChatReportForm> createState() => _ChatReportFormState();
}

class _ChatReportFormState extends ConsumerState<_ChatReportForm> {
  final _note = TextEditingController();
  ChatReportReason? _reason;
  var _busy = false;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final reason = _reason;
    if (reason == null) return;
    setState(() => _busy = true);
    try {
      await ref.read(chatManageProvider).report(widget.row, reason, _note.text);
      if (!mounted) return;
      designToast(context, context.tr('chat.manage.report_sent'));
      Navigator.pop(context);
    } catch (error) {
      if (!mounted) return;
      setState(() => _busy = false);
      designToast(context, chatErrorMessage(context, error));
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: DesignSpace.field,
    children: [
      DesignLabel(context.tr('chat.manage.report_body')),
      DesignSection(
        children: [
          for (final r in ChatReportReason.values)
            DesignTile(
              icon: _reason == r ? TmsIcons.checkCircleFilled : TmsIcons.circle,
              color: _reason == r ? DesignColor.purple : null,
              title: context.tr('chat.manage.reasons.${r.name}'),
              subtitle: context.tr('chat.manage.reason_hints.${r.name}'),
              onTap: () => setState(() => _reason = r),
            ),
        ],
      ),
      TmsTextField(
        label: context.tr('chat.manage.report_note'),
        hint: context.tr('chat.manage.report_note_hint'),
        controller: _note,
        minLines: 2,
        maxLines: 4,
        maxLength: 500,
      ),
      TmsButton(
        label: context.tr('chat.manage.report_send'),
        busy: _busy,
        onPressed: _reason == null ? null : _send,
      ),
    ],
  );
}
