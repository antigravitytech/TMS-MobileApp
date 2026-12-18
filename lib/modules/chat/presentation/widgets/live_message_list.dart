part of '../conversation_screen.dart';

/// A conversation's messages, newest at the bottom. The list is reversed, so
/// it opens on the latest message and stays there as new ones arrive; day
/// labels sit above each day's first message, and people typing show as a
/// bubble where their message will land.
class _LiveMessageList extends StatelessWidget {
  const _LiveMessageList({
    required this.messages,
    required this.controller,
    required this.typists,
    required this.named,
    required this.onRetry,
    required this.onActions,
    required this.onReply,
    required this.onThread,
    required this.onReact,
    required this.onVote,
    required this.refreshFile,
  });
  final List<ChatMessage> messages;
  final ScrollController controller;
  final List<ChatTypist> typists;

  /// Whether the typing bubble names who is typing (groups and channels).
  final bool named;
  final ValueChanged<ChatMessage> onRetry, onActions, onReply, onThread;
  final void Function(ChatMessage message, String emoji) onReact;
  final void Function(ChatMessage message, String option) onVote;
  final Future<String?> Function(ChatMessage message, ChatAttachment file)
  refreshFile;

  @override
  Widget build(BuildContext context) {
    final locale = context.locale.toString();
    final items = <Widget>[
      if (messages.isEmpty && typists.isEmpty)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Center(child: DesignLabel(context.tr('chat.say_hello'))),
        ),
      for (final (i, m) in messages.indexed) ...[
        if (i == 0 || !DateUtils.isSameDay(messages[i - 1].at, m.at))
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Center(
              child: DesignLabel(
                DateUtils.isSameDay(m.at, DateTime.now())
                    ? context.tr('common.today')
                    : DateFormat.MMMEd(locale).format(m.at),
              ),
            ),
          ),
        if (m.system)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Center(child: DesignLabel(m.body)),
          )
        else
          _SwipeToReply(
            key: ValueKey(m.id),
            onReply: m.local ? null : () => onReply(m),
            child: _LiveMessage(
              message: m,
              onRetry: () => onRetry(m),
              onHeart: () => onActions(m),
              onThread: () => onThread(m),
              onReact: (emoji) => onReact(m, emoji),
              onVote: (option) => onVote(m, option),
              refreshFile: (file) => refreshFile(m, file),
            ),
          ),
      ],
      if (typists.isNotEmpty)
        _TypingBubble(
          key: const ValueKey('typing'),
          typists: typists,
          named: named,
        ),
    ];
    return ListView.builder(
      controller: controller,
      reverse: true,
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 14),
      itemCount: items.length,
      itemBuilder: (_, i) => items[items.length - 1 - i],
    );
  }
}
