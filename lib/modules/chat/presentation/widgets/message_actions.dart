part of '../conversation_screen.dart';

const _quickEmoji = ['👍', '❤️', '😂', '🎉', '🙏', '👀'];

enum _MessageAction { copy, pin, edit, delete }

/// Long-press menu on a server message: react, copy, pin, edit, delete.
Future<void> _showMessageActions(
  BuildContext context,
  WidgetRef ref,
  String conversationId,
  ChatMessage m,
) async {
  final thread = ref.read(chatThreadProvider(conversationId).notifier);
  Future<void> run(Future<void> Function() action, [String? toast]) async {
    try {
      await action();
      if (toast != null && context.mounted) {
        designToast(context, toast);
      }
    } catch (error) {
      if (context.mounted) {
        designToast(context, chatErrorMessage(context, error));
      }
    }
  }

  final choice = await designSheet<Object>(
    context,
    title: '',
    builder: (sheet) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            for (final e in _quickEmoji)
              Semantics(
                button: true,
                label: '${sheet.tr('chat.actions.react')} $e',
                child: InkWell(
                  borderRadius: BorderRadius.circular(22),
                  onTap: () => Navigator.pop(sheet, e),
                  child: Container(
                    width: 46,
                    height: 46,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: m.reactions.any((r) => r.emoji == e && r.mine)
                          ? DesignColor.purple.withValues(alpha: .3)
                          : sheet.raised,
                      shape: BoxShape.circle,
                    ),
                    child: Text(e, style: const TextStyle(fontSize: 22)),
                  ),
                ),
              ),
          ],
        ),
        DesignSection(
          children: [
            if (m.body.isNotEmpty)
              DesignTile(
                icon: TmsIcons.copy,
                title: sheet.tr('chat.actions.copy'),
                onTap: () => Navigator.pop(sheet, _MessageAction.copy),
              ),
            DesignTile(
              icon: TmsIcons.pin,
              title: sheet.tr(
                m.pinned ? 'chat.actions.unpin' : 'chat.actions.pin',
              ),
              onTap: () => Navigator.pop(sheet, _MessageAction.pin),
            ),
            if (m.mine && m.body.isNotEmpty && m.task == null && m.poll == null)
              DesignTile(
                icon: TmsIcons.edit,
                title: sheet.tr('chat.actions.edit'),
                onTap: () => Navigator.pop(sheet, _MessageAction.edit),
              ),
            if (m.mine)
              DesignTile(
                icon: TmsIcons.delete,
                color: DesignColor.red,
                title: sheet.tr('chat.actions.delete'),
                onTap: () => Navigator.pop(sheet, _MessageAction.delete),
              ),
          ],
        ),
      ],
    ),
  );
  if (choice == null || !context.mounted) return;
  switch (choice) {
    case final String emoji:
      await run(() => thread.react(m, emoji));
    case _MessageAction.copy:
      await Clipboard.setData(ClipboardData(text: m.body));
      if (context.mounted) {
        designToast(context, context.tr('chat.actions.copied'));
      }
    case _MessageAction.pin:
      await run(() => thread.pin(m));
    case _MessageAction.edit:
      final input = TextEditingController(text: m.body);
      final body = await designSheet<String>(
        context,
        title: context.tr('chat.actions.edit_title'),
        builder: (sheet) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 14,
          children: [
            KitInput(controller: input, hint: '', lines: 3, autofocus: true),
            DesignButton(
              sheet.tr('chat.actions.save'),
              onPressed: () => Navigator.pop(sheet, input.text.trim()),
            ),
          ],
        ),
      );
      input.dispose();
      if (body == null || body.isEmpty || body == m.body || !context.mounted) {
        return;
      }
      await run(() => thread.edit(m, body));
    case _MessageAction.delete:
      if (!await showTmsConfirmDialog(
        context,
        title: context.tr('chat.actions.delete_title'),
        message: context.tr('chat.actions.delete_body'),
        confirmLabel: context.tr('chat.actions.delete'),
        icon: TmsIcons.delete,
        destructive: true,
      )) {
        return;
      }
      if (!context.mounted) return;
      await run(() => thread.delete(m), context.tr('chat.actions.deleted'));
  }
}

/// Notifications, pinned messages and shared files for a conversation.
Future<void> _showChatDetails(BuildContext context, String conversationId) =>
    designSheet<void>(
      context,
      title: context.tr('chat.details.title'),
      builder: (_) => _ChatDetails(conversationId),
    );

class _ChatDetails extends ConsumerStatefulWidget {
  const _ChatDetails(this.id);
  final String id;
  @override
  ConsumerState<_ChatDetails> createState() => _ChatDetailsState();
}

class _ChatDetailsState extends ConsumerState<_ChatDetails> {
  ChatNotify? _notify;

  Future<void> _set(ChatNotify n) async {
    final previous = _notify;
    setState(() => _notify = n);
    try {
      await ref.read(chatRepositoryProvider).setNotify(widget.id, n);
      if (mounted) {
        designToast(context, context.tr('chat.details.notify_saved'));
      }
    } catch (error) {
      if (!mounted) return;
      setState(() => _notify = previous);
      designToast(context, chatErrorMessage(context, error));
    }
  }

  @override
  Widget build(BuildContext context) {
    final pinned = ref.watch(chatPinnedProvider(widget.id));
    final files = ref.watch(chatFilesProvider(widget.id));
    final day = DateFormat.MMMd(context.locale.toString());
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        DesignLabel(context.tr('chat.details.notify')),
        DesignChoices(
          scroll: false,
          items: [
            for (final n in ChatNotify.values)
              context.tr('chat.details.notify_${n.name}'),
          ],
          selected: (_notify ?? ChatNotify.all).index,
          onChanged: (i) => _set(ChatNotify.values[i]),
        ),
        DesignTitle(context.tr('chat.details.pinned')),
        switch (pinned) {
          AsyncValue(value: final list?) when list.isEmpty => DesignLabel(
            context.tr('chat.details.no_pinned'),
          ),
          AsyncValue(value: final list?) => DesignSection(
            children: [
              for (final m in list)
                DesignTile(
                  icon: TmsIcons.pin,
                  title: m.body.isEmpty ? '…' : m.body,
                  subtitle: '${m.sender} · ${day.format(m.at)}',
                ),
            ],
          ),
          AsyncValue(:final error?) => DesignLabel(
            chatErrorMessage(context, error),
          ),
          _ => const LinearProgressIndicator(),
        },
        DesignTitle(context.tr('chat.details.files')),
        switch (files) {
          AsyncValue(value: final list?) when list.isEmpty => DesignLabel(
            context.tr('chat.details.no_files'),
          ),
          AsyncValue(value: final list?) => DesignSection(
            children: [
              for (final (file, sender) in list)
                DesignTile(
                  icon: TmsIcons.file,
                  title: file.name,
                  subtitle: context.tr(
                    'chat.details.shared_by',
                    namedArgs: {'name': sender},
                  ),
                  onTap: file.url == null
                      ? null
                      : () => BrowserService.open(Uri.parse(file.url!)),
                ),
            ],
          ),
          AsyncValue(:final error?) => DesignLabel(
            chatErrorMessage(context, error),
          ),
          _ => const LinearProgressIndicator(),
        },
      ],
    );
  }
}
