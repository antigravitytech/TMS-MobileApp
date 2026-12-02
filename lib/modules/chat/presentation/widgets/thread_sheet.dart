part of '../conversation_screen.dart';

/// A thread: the root message, its replies, and a box to reply in it.
/// In a channel, a reply can also be posted in the channel itself.
Future<void> _showThreadSheet(
  BuildContext context,
  ChatRow conversation,
  ChatMessage root,
) => designSheet<void>(
  context,
  title: context.tr('chat.thread.title'),
  builder: (_) => _ThreadSheet((
    conversationId: conversation.id,
    rootId: root.id,
  ), channel: conversation.kind == 'channel'),
);

class _ThreadSheet extends ConsumerStatefulWidget {
  const _ThreadSheet(this.target, {required this.channel});
  final ChatThreadKey target;
  final bool channel;
  @override
  ConsumerState<_ThreadSheet> createState() => _ThreadSheetState();
}

class _ThreadSheetState extends ConsumerState<_ThreadSheet> {
  final input = TextEditingController();
  var busy = false;
  var alsoToChannel = false;

  @override
  void dispose() {
    input.dispose();
    super.dispose();
  }

  Future<void> _act(Future<void> Function() action) async {
    try {
      await action();
    } catch (error) {
      if (mounted) designToast(context, chatErrorMessage(context, error));
    }
  }

  Future<void> _send() async {
    final text = input.text.trim();
    if (text.isEmpty || busy) return;
    setState(() => busy = true);
    await _act(() async {
      await ref
          .read(chatRepliesProvider(widget.target).notifier)
          .send(text, alsoToChannel: alsoToChannel);
      input.clear();
    });
    if (mounted) setState(() => busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final k = widget.target;
    final root = ref
        .watch(chatThreadProvider(k.conversationId))
        .value
        ?.where((m) => m.id == k.rootId)
        .firstOrNull;
    final replies = ref.watch(chatRepliesProvider(k));
    final thread = ref.read(chatThreadProvider(k.conversationId).notifier);
    final notifier = ref.read(chatRepliesProvider(k).notifier);
    Widget message(ChatMessage m, void Function(String) react) => _LiveMessage(
      message: m,
      onRetry: () {},
      onHeart: () {},
      onVote: (_) {},
      onReact: (emoji) => _act(() async => react(emoji)),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 10,
      children: [
        if (root != null) message(root, (e) => thread.react(root, e)),
        switch (replies) {
          AsyncValue(value: final list?) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 10,
            children: [
              DesignLabel(
                list.isEmpty
                    ? context.tr('chat.thread.no_replies')
                    : context.plural('chat.thread.replies', list.length),
              ),
              for (final m in list) message(m, (e) => notifier.react(m, e)),
            ],
          ),
          AsyncValue(:final error?) => DesignLabel(
            chatErrorMessage(context, error),
          ),
          _ => const LinearProgressIndicator(),
        },
        if (widget.channel)
          CheckboxListTile.adaptive(
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            activeColor: DesignColor.purple,
            value: alsoToChannel,
            onChanged: (v) => setState(() => alsoToChannel = v ?? false),
            title: Text(context.tr('chat.thread.also_channel')),
          ),
        Row(
          spacing: 10,
          children: [
            Expanded(
              child: KitInput(
                controller: input,
                hint: context.tr('chat.thread.reply_hint'),
                lines: 2,
              ),
            ),
            KitIconButton(
              icon: TmsIcons.send,
              tooltip: context.tr('chat.thread.send'),
              primary: true,
              onPressed: _send,
            ),
          ],
        ),
      ],
    );
  }
}

/// "Replying to Tunde" above the composer, with a cancel button.
class _ReplyBanner extends StatelessWidget {
  const _ReplyBanner({required this.quote, required this.onCancel});
  final ChatQuote quote;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.fromLTRB(16, 0, 16, 6),
    padding: const EdgeInsets.fromLTRB(12, 6, 4, 6),
    decoration: BoxDecoration(
      color: context.panel,
      borderRadius: BorderRadius.circular(14),
      border: Border(left: BorderSide(color: context.lavender, width: 3)),
    ),
    child: Row(
      children: [
        Expanded(
          child: _QuoteText(
            title: context.tr(
              'chat.thread.replying_to',
              namedArgs: {'name': quote.sender},
            ),
            preview: quote.preview,
          ),
        ),
        IconButton(
          tooltip: context.tr('chat.thread.cancel_reply'),
          icon: const Icon(TmsIcons.close, size: 18),
          onPressed: onCancel,
        ),
      ],
    ),
  );
}

/// The quoted message inside a bubble.
class _QuoteBlock extends StatelessWidget {
  const _QuoteBlock(this.quote);
  final ChatQuote quote;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(10, 6, 10, 6),
    decoration: BoxDecoration(
      color: context.foreground.withValues(alpha: .06),
      borderRadius: BorderRadius.circular(10),
      border: Border(left: BorderSide(color: context.lavender, width: 3)),
    ),
    child: _QuoteText(
      title: quote.sender.isEmpty
          ? context.tr('chat.thread.message')
          : quote.sender,
      preview: quote.preview,
    ),
  );
}

class _QuoteText extends StatelessWidget {
  const _QuoteText({required this.title, required this.preview});
  final String title, preview;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    children: [
      Text(
        title,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: context.lavender,
        ),
      ),
      if (preview.isNotEmpty)
        Text(
          preview,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontSize: 12.5, color: context.muted),
        ),
    ],
  );
}
