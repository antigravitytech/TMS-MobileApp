part of '../conversation_screen.dart';

/// One server message: sender, text, files, task card or poll, then time,
/// hearts and, for mine, the delivery mark.
class _LiveMessage extends StatelessWidget {
  const _LiveMessage({
    required this.message,
    required this.onRetry,
    required this.onHeart,
    required this.onVote,
    required this.onReact,
    this.onThread,
  });
  final ChatMessage message;

  /// Opens the thread; null inside the thread sheet.
  final VoidCallback? onThread;

  /// [onHeart] opens the message actions; [onReact] toggles one emoji.
  final VoidCallback onRetry, onHeart;
  final ValueChanged<String> onReact;
  final ValueChanged<String> onVote;

  @override
  Widget build(BuildContext context) {
    final m = message;
    return GestureDetector(
      onTap: m.delivery == ChatDelivery.failed ? onRetry : null,
      onLongPress: m.local ? null : onHeart,
      child: _Bubble(
        mine: m.mine,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 4,
          children: [
            if (!m.mine && m.sender.isNotEmpty)
              Text(
                m.sender,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: context.lavender,
                ),
              ),
            if (m.quote case final quote?) _QuoteBlock(quote),
            if (m.task case final task?) _TaskCard(task),
            if (m.poll case final poll?)
              _PollCard(poll: poll, onVote: m.local ? null : onVote),
            if (m.body.isNotEmpty) Text(m.body),
            if (m.attachments.isNotEmpty) _MessageAttachments(m.attachments),
            if (m.reactions.isNotEmpty)
              Wrap(
                spacing: 6,
                runSpacing: 4,
                children: [
                  for (final r in m.reactions)
                    InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () => onReact(r.emoji),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: r.mine
                              ? DesignColor.purple.withValues(alpha: .28)
                              : context.raised,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          '${r.emoji} ${r.count}',
                          style: const TextStyle(fontSize: 12),
                        ),
                      ),
                    ),
                ],
              ),
            if (m.thread case final t? when onThread != null)
              InkWell(
                onTap: onThread,
                borderRadius: BorderRadius.circular(8),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    spacing: 6,
                    children: [
                      Icon(TmsIcons.thread, size: 14, color: context.lavender),
                      Text(
                        context.plural('chat.thread.replies', t.replies),
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: context.lavender,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            Row(
              mainAxisSize: MainAxisSize.min,
              spacing: 4,
              children: [
                Text(
                  DateFormat.Hm(context.locale.toString()).format(m.at),
                  style: TextStyle(fontSize: 11, color: context.muted),
                ),
                if (m.mine) _DeliveryMark(m),
                if (m.pinned)
                  Icon(TmsIcons.pin, size: 12, color: context.lavender),
                if (m.edited)
                  Text(
                    context.tr('chat.actions.edited'),
                    style: TextStyle(fontSize: 11, color: context.muted),
                  ),
                if (m.reactions.isEmpty && m.hearts > 0) ...[
                  Icon(
                    TmsIcons.heart,
                    size: 14,
                    color: m.hearted ? DesignColor.red : context.muted,
                  ),
                  if (m.hearts > 1)
                    Text('${m.hearts}', style: const TextStyle(fontSize: 11)),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Clock while sending, a grey double tick once delivered, a blue one once
/// seen, and a warning with a retry hint when sending failed.
class _DeliveryMark extends StatelessWidget {
  const _DeliveryMark(this.message);
  final ChatMessage message;

  @override
  Widget build(BuildContext context) {
    final (icon, color, label) = switch (message.delivery) {
      ChatDelivery.sending => (TmsIcons.clock, context.muted, 'chat.sending'),
      ChatDelivery.failed => (
        TmsIcons.warning,
        DesignColor.red,
        'chat.not_sent',
      ),
      ChatDelivery.delivered => (
        TmsIcons.checkDouble,
        context.muted,
        'chat.delivered',
      ),
      ChatDelivery.seen => (
        TmsIcons.checkDouble,
        DesignColor.blue,
        'chat.seen',
      ),
    };
    return Semantics(
      label: context.tr(label),
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 4,
        children: [
          AnimatedSwitcher(
            duration: DesignMotion.duration(context, DesignMotion.fast),
            child: Icon(
              icon,
              key: ValueKey(message.delivery),
              size: 14,
              color: color,
            ),
          ),
          if (message.delivery == ChatDelivery.failed)
            Text(
              context.tr('chat.tap_to_retry'),
              style: const TextStyle(fontSize: 11, color: DesignColor.red),
            ),
        ],
      ),
    );
  }
}
