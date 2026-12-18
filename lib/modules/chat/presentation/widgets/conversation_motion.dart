part of '../conversation_screen.dart';

class _VoicePreview extends StatefulWidget {
  const _VoicePreview({required this.duration});
  final String duration;
  @override
  State<_VoicePreview> createState() => _VoicePreviewState();
}

class _VoicePreviewState extends State<_VoicePreview>
    with SingleTickerProviderStateMixin {
  late final clock = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 1),
  );
  static const bars = [
    8,
    14,
    20,
    12,
    24,
    18,
    10,
    22,
    16,
    26,
    12,
    8,
    18,
    22,
    14,
    10,
    20,
    24,
    12,
    16,
    10,
    6,
  ];
  bool playing = false;
  @override
  void dispose() {
    clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Row(
    spacing: 8,
    children: [
      IconButton.filled(
        tooltip: context.tr(
          playing ? 'chat.pause_voice_message' : 'chat.play_voice_message',
        ),
        icon: Icon(playing ? TmsIcons.pause : TmsIcons.play),
        onPressed: () => setState(() {
          playing = !playing;
          if (playing && !MediaQuery.disableAnimationsOf(context)) {
            clock.repeat();
          } else {
            clock.stop();
          }
        }),
      ),
      Expanded(
        child: AnimatedBuilder(
          animation: clock,
          builder: (_, _) => SizedBox(
            height: 28,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                for (final (i, h) in bars.indexed)
                  Flexible(
                    child: Container(
                      width: 3,
                      height:
                          h *
                          (playing
                              ? 0.7 +
                                    .3 *
                                        math.cos(
                                          2 *
                                              math.pi *
                                              (clock.value - i % 6 * .1),
                                        )
                              : 1.0),
                      decoration: BoxDecoration(
                        color: playing ? context.lavender : context.muted,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
      DesignLabel(widget.duration),
    ],
  );
}

/// Three dots rising in a wave, as on the web: someone is typing.
class _TypingDots extends StatefulWidget {
  const _TypingDots();
  @override
  State<_TypingDots> createState() => _TypingDotsState();
}

class _TypingDotsState extends State<_TypingDots>
    with SingleTickerProviderStateMixin {
  late final clock = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1200),
  );
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      clock.stop();
    } else if (!clock.isAnimating) {
      clock.repeat();
    }
  }

  @override
  void dispose() {
    clock.dispose();
    super.dispose();
  }

  /// Each dot rises and brightens in the first 30% of its turn, then
  /// settles; the next one starts 160 ms later.
  static double _lift(double t) {
    final phase = t % 1;
    if (phase >= .6) return 0;
    return math.sin(math.pi * phase / .6);
  }

  @override
  Widget build(BuildContext context) => Semantics(
    label: context.tr('chat.typing'),
    child: SizedBox(
      height: 16,
      child: AnimatedBuilder(
        animation: clock,
        builder: (_, _) => Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 5,
          children: [
            for (var i = 0; i < 3; i++)
              () {
                final lift = clock.isAnimating
                    ? _lift(clock.value - i * 160 / 1200)
                    : 0.0;
                return Transform.translate(
                  offset: Offset(0, -4 * lift),
                  child: Container(
                    width: 7,
                    height: 7,
                    decoration: BoxDecoration(
                      color: context.lavender.withValues(
                        alpha: .45 + .55 * lift,
                      ),
                      shape: BoxShape.circle,
                    ),
                  ),
                );
              }(),
          ],
        ),
      ),
    ),
  );
}

/// "Ada is typing…" for a group, or plain "typing…" in a direct chat, whose
/// header already names the person. Null when nobody is typing.
String? _typingStatus(
  BuildContext context,
  List<ChatTypist> typists, {
  required bool named,
}) => switch (typists.map((t) => t.name).toList()) {
  [] => null,
  _ when !named => context.tr('chat.typing'),
  [final one] => context.tr('chat.typing_one', namedArgs: {'name': one}),
  [final a, final b] => context.tr(
    'chat.typing_two',
    namedArgs: {'a': a, 'b': b},
  ),
  final names => context.plural('chat.typing_many', names.length),
};

/// The bubble where the next message will land while people type: dots,
/// with names in a group, sliding in from below.
class _TypingBubble extends StatelessWidget {
  const _TypingBubble({super.key, required this.typists, required this.named});
  final List<ChatTypist> typists;

  /// Whether to say who it is; a direct chat's header already does.
  final bool named;

  @override
  Widget build(BuildContext context) {
    final who = _typingStatus(context, typists, named: true) ?? '';
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: DesignMotion.duration(context, DesignMotion.fast),
      curve: DesignMotion.curve,
      builder: (context, t, child) => Opacity(
        opacity: t,
        child: Transform.translate(
          offset: Offset(0, 8 * (1 - t)),
          child: child,
        ),
      ),
      child: Semantics(
        liveRegion: true,
        label: who,
        excludeSemantics: true,
        child: _Bubble(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 6,
            children: [
              if (named)
                Text(
                  who,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: context.lavender,
                  ),
                ),
              const _TypingDots(),
            ],
          ),
        ),
      ),
    );
  }
}

/// Drag a message to the right to reply to it, as in WhatsApp: the bubble
/// follows the finger, a reply arrow grows in behind it, and letting go past
/// the mark quotes the message in the composer.
class _SwipeToReply extends StatefulWidget {
  const _SwipeToReply({super.key, required this.child, this.onReply});
  final Widget child;

  /// Null turns the swipe off, such as for a message still sending.
  final VoidCallback? onReply;

  @override
  State<_SwipeToReply> createState() => _SwipeToReplyState();
}

class _SwipeToReplyState extends State<_SwipeToReply>
    with SingleTickerProviderStateMixin {
  /// How far to drag before letting go replies, and the most it moves.
  static const mark = 64.0, limit = 88.0;
  late final settle = AnimationController(vsync: this)..addListener(_settle);
  double offset = 0, from = 0;
  bool armed = false;

  @override
  void dispose() {
    settle.dispose();
    super.dispose();
  }

  void _settle() => setState(
    () => offset = from * (1 - Curves.easeOut.transform(settle.value)),
  );

  void _drag(DragUpdateDetails d) {
    // Past the mark it drags with resistance, up to the limit.
    final next = offset + d.delta.dx * (offset > mark ? .35 : 1);
    setState(() => offset = next.clamp(0.0, limit));
    if (!armed && offset >= mark) {
      armed = true;
      unawaited(HapticFeedback.lightImpact());
    } else if (armed && offset < mark) {
      armed = false;
    }
  }

  void _release() {
    if (armed) widget.onReply?.call();
    armed = false;
    from = offset;
    settle.duration = DesignMotion.duration(context, DesignMotion.fast);
    unawaited(settle.forward(from: 0));
  }

  @override
  Widget build(BuildContext context) {
    if (widget.onReply == null) return widget.child;
    final progress = (offset / mark).clamp(0.0, 1.0);
    return GestureDetector(
      onHorizontalDragStart: (_) => settle.stop(),
      onHorizontalDragUpdate: _drag,
      onHorizontalDragEnd: (_) => _release(),
      onHorizontalDragCancel: _release,
      child: Stack(
        children: [
          Positioned(
            left: 0,
            top: 0,
            bottom: 8,
            child: Center(
              child: Opacity(
                opacity: progress,
                child: Transform.scale(
                  scale: .6 + .4 * progress,
                  child: Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      color: armed
                          ? DesignColor.purple.withValues(alpha: .3)
                          : context.panel,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      TmsIcons.reply,
                      size: 16,
                      color: context.lavender,
                    ),
                  ),
                ),
              ),
            ),
          ),
          Transform.translate(offset: Offset(offset, 0), child: widget.child),
        ],
      ),
    );
  }
}
