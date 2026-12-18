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
    this.refreshFile,
  });
  final ChatMessage message;

  /// Fetches a fresh link for one of its files when the old one fails.
  final Future<String?> Function(ChatAttachment file)? refreshFile;

  /// Opens the thread; null inside the thread sheet.
  final VoidCallback? onThread;

  /// [onHeart] opens the message actions; [onReact] toggles one emoji.
  final VoidCallback onRetry, onHeart;
  final ValueChanged<String> onReact;
  final ValueChanged<String> onVote;

  @override
  Widget build(BuildContext context) {
    final m = message;
    final media = [
      for (final a in m.attachments)
        if (a.media) a,
    ];
    final files = [
      for (final a in m.attachments)
        if (!a.media) a,
    ];
    // Pictures alone carry their time on them, as on WhatsApp.
    final bare =
        media.isNotEmpty &&
        m.body.isEmpty &&
        files.isEmpty &&
        m.reactions.isEmpty &&
        m.quote == null &&
        m.task == null &&
        m.poll == null &&
        (m.thread == null || onThread == null);
    // Pictures and file cards sit in a snug 4 px frame; text beside them
    // keeps a little inset from the bubble's edge.
    final framed = media.isNotEmpty || files.any((f) => f.kind != 'audio');
    Widget inset(Widget child) => !framed
        ? child
        : Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: child,
          );
    final column = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 4,
      children: [
        if (!m.mine && m.sender.isNotEmpty)
          inset(
            Padding(
              padding: EdgeInsets.only(top: framed ? 2 : 0),
              child: Text(
                m.sender,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: context.lavender,
                ),
              ),
            ),
          ),
        if (m.quote case final quote?) _QuoteBlock(quote),
        if (media.isNotEmpty)
          _MediaAlbum(
            items: media,
            hero: m.id,
            sending: m.delivery == ChatDelivery.sending,
            overlay: bare ? _MessageMeta(m, onPicture: true) : null,
            onOpen: (i) => _openMediaViewer(
              context,
              items: media,
              index: i,
              hero: m.id,
              title: m.mine ? context.tr('chat.you') : m.sender,
              at: m.at,
            ),
          ),
        if (m.task case final task?) _TaskCard(task),
        if (m.poll case final poll?)
          _PollCard(poll: poll, onVote: m.local ? null : onVote),
        if (m.body.isNotEmpty) inset(Text(m.body)),
        if (files.isNotEmpty) _MessageAttachments(files, refresh: refreshFile),
        if (m.reactions.isNotEmpty)
          inset(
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
          ),
        if (m.thread case final t? when onThread != null)
          inset(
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
          ),
        if (!bare)
          !framed
              ? _MessageMeta(m)
              : Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(6, 0, 6, 2),
                    child: _MessageMeta(m),
                  ),
                ),
      ],
    );
    return GestureDetector(
      onTap: m.delivery == ChatDelivery.failed ? onRetry : null,
      onLongPress: m.local ? null : onHeart,
      child: _Bubble(
        mine: m.mine,
        padding: !framed
            ? const EdgeInsets.symmetric(horizontal: 14, vertical: 10)
            : const EdgeInsets.all(4),
        child: media.isEmpty
            ? column
            : ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: _MediaAlbum.width),
                child: column,
              ),
      ),
    );
  }
}

/// Time, delivery, pin, edited and hearts under a message; on a picture,
/// white on a dark pill.
class _MessageMeta extends StatelessWidget {
  const _MessageMeta(this.message, {this.onPicture = false});
  final ChatMessage message;
  final bool onPicture;

  @override
  Widget build(BuildContext context) {
    final m = message;
    final faint = onPicture ? Colors.white : context.muted;
    final row = Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 4,
      children: [
        Text(
          DateFormat.Hm(context.locale.toString()).format(m.at),
          style: TextStyle(fontSize: 11, color: faint),
        ),
        if (m.mine) _DeliveryMark(m, onPicture: onPicture),
        if (m.pinned)
          Icon(
            TmsIcons.pin,
            size: 12,
            color: onPicture ? Colors.white : context.lavender,
          ),
        if (m.edited)
          Text(
            context.tr('chat.actions.edited'),
            style: TextStyle(fontSize: 11, color: faint),
          ),
        if (m.reactions.isEmpty && m.hearts > 0) ...[
          Icon(
            TmsIcons.heart,
            size: 14,
            color: m.hearted ? DesignColor.red : faint,
          ),
          if (m.hearts > 1)
            Text(
              '${m.hearts}',
              style: TextStyle(
                fontSize: 11,
                color: onPicture ? Colors.white : null,
              ),
            ),
        ],
      ],
    );
    return onPicture ? _MediaChip(child: row) : row;
  }
}

/// Clock while sending, a grey double tick once delivered, a blue one once
/// seen, and a warning with a retry hint when sending failed.
class _DeliveryMark extends StatelessWidget {
  const _DeliveryMark(this.message, {this.onPicture = false});
  final ChatMessage message;
  final bool onPicture;

  @override
  Widget build(BuildContext context) {
    final muted = onPicture ? Colors.white : context.muted;
    final (icon, color, label) = switch (message.delivery) {
      ChatDelivery.sending => (TmsIcons.clock, muted, 'chat.sending'),
      ChatDelivery.failed => (
        TmsIcons.warning,
        DesignColor.red,
        'chat.not_sent',
      ),
      ChatDelivery.delivered => (TmsIcons.checkDouble, muted, 'chat.delivered'),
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
