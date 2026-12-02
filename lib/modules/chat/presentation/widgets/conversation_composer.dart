part of '../conversation_screen.dart';

class _ConversationComposer extends StatelessWidget {
  const _ConversationComposer({
    required this.input,
    required this.firstName,
    required this.send,
    this.onMenu,
    this.focus,
    this.ready = false,
    this.recording,
    this.onRecord,
    this.onCancelRecording,
    this.onSendRecording,
  });
  final TextEditingController input;
  final String firstName;
  final VoidCallback send;

  /// Opens the "+" menu; null where the thread has no server actions.
  final VoidCallback? onMenu;
  final FocusNode? focus;

  /// Something besides text, such as files, is ready to send.
  final bool ready;

  /// The voice note being recorded, which replaces the text field.
  final VoiceRecording? recording;
  final VoidCallback? onRecord, onCancelRecording, onSendRecording;

  @override
  Widget build(BuildContext context) {
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(24),
      borderSide: BorderSide(color: context.outline),
    );
    final voice = recording;
    return Container(
      decoration: BoxDecoration(
        color: context.background,
        border: Border(
          top: BorderSide(color: context.outline.withValues(alpha: .08)),
        ),
      ),
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
      child: Row(
        spacing: 8,
        children: [
          if (voice != null)
            IconButton(
              tooltip: context.tr('chat.cancel_recording'),
              onPressed: onCancelRecording,
              icon: const Icon(
                TmsIcons.delete,
                size: 20,
                color: DesignColor.red,
              ),
            )
          else if (onMenu == null)
            Tooltip(
              message: context.tr('chat.attach_action'),
              child: const SizedBox.square(
                dimension: 44,
                child: Icon(TmsIcons.add, size: 20),
              ),
            )
          else
            IconButton(
              tooltip: context.tr('chat.attach_action'),
              onPressed: onMenu,
              icon: const Icon(TmsIcons.add, size: 20),
            ),
          Expanded(
            child: AnimatedSwitcher(
              duration: DesignMotion.duration(context, DesignMotion.fast),
              child: voice != null
                  ? _RecordingField(
                      key: const ValueKey('rec'),
                      recording: voice,
                    )
                  : TextField(
                      key: const ValueKey('text'),
                      controller: input,
                      focusNode: focus,
                      onSubmitted: (_) => send(),
                      textInputAction: TextInputAction.send,
                      style: const TextStyle(fontSize: 15, letterSpacing: 0),
                      decoration: InputDecoration(
                        hintText: context.tr(
                          'chat.message_person',
                          namedArgs: {'name': firstName},
                        ),
                        hintStyle: TextStyle(
                          color: context.muted,
                          fontSize: 14,
                          letterSpacing: 0,
                        ),
                        isDense: true,
                        filled: true,
                        fillColor: context.panel,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 13,
                        ),
                        enabledBorder: border,
                        focusedBorder: border.copyWith(
                          borderSide: const BorderSide(
                            color: DesignColor.purple,
                          ),
                        ),
                      ),
                    ),
            ),
          ),
          if (voice != null)
            IconButton.filled(
              tooltip: context.tr('chat.send_voice_note'),
              onPressed: onSendRecording,
              icon: const Icon(TmsIcons.send, size: 20),
              style: IconButton.styleFrom(
                backgroundColor: DesignColor.purple,
                foregroundColor: DesignColor.ink,
              ),
            )
          else
            ValueListenableBuilder(
              valueListenable: input,
              builder: (_, value, _) {
                if (ready || value.text.trim().isNotEmpty) {
                  return IconButton.filled(
                    tooltip: context.tr('chat.send'),
                    onPressed: send,
                    icon: const Icon(TmsIcons.send, size: 20),
                    style: IconButton.styleFrom(
                      backgroundColor: DesignColor.purple,
                      foregroundColor: DesignColor.ink,
                    ),
                  );
                }
                return IconButton(
                  tooltip: context.tr('chat.record_voice_message'),
                  onPressed: onRecord,
                  style: IconButton.styleFrom(
                    backgroundColor: context.panel,
                    side: BorderSide(color: context.outline),
                    fixedSize: const Size(44, 44),
                  ),
                  icon: const Icon(TmsIcons.microphone, size: 19),
                );
              },
            ),
        ],
      ),
    );
  }
}

/// The text field's shape while recording: a pulsing dot, the time and the
/// live waveform of recent input levels.
class _RecordingField extends StatelessWidget {
  const _RecordingField({super.key, required this.recording});
  final VoiceRecording recording;

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    label: context.tr('chat.recording'),
    child: Container(
      height: 46,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        color: context.panel,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: DesignColor.purple),
      ),
      child: Row(
        spacing: 10,
        children: [
          const _PulsingDot(),
          Text(
            _voiceClock(recording.elapsed),
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
          Expanded(
            child: _Waveform(
              levels: [
                ...List.filled(
                  math.max(
                    0,
                    VoiceRecordingController.bars - recording.levels.length,
                  ),
                  0.0,
                ),
                ...recording.levels,
              ],
              progress: 1,
              active: context.lavender,
              idle: context.muted,
              animate: true,
            ),
          ),
        ],
      ),
    ),
  );
}

String _voiceClock(Duration d) =>
    '${d.inMinutes}:${(d.inSeconds % 60).toString().padLeft(2, '0')}';

class _PulsingDot extends StatefulWidget {
  const _PulsingDot();
  @override
  State<_PulsingDot> createState() => _PulsingDotState();
}

class _PulsingDotState extends State<_PulsingDot>
    with SingleTickerProviderStateMixin {
  late final pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      pulse.value = 1;
    } else if (!pulse.isAnimating) {
      pulse.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(
    opacity: Tween(begin: .35, end: 1.0).animate(pulse),
    child: Container(
      width: 9,
      height: 9,
      decoration: const BoxDecoration(
        color: DesignColor.red,
        shape: BoxShape.circle,
      ),
    ),
  );
}

/// Rounded bars for [levels] (0–1). Bars before [progress] use [active].
class _Waveform extends StatelessWidget {
  const _Waveform({
    required this.levels,
    required this.progress,
    required this.active,
    required this.idle,
    this.animate = false,
    this.height = 28,
  });
  final List<double> levels;
  final double progress, height;
  final Color active, idle;
  final bool animate;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: height,
    child: Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        for (final (i, level) in levels.indexed)
          Flexible(
            child: AnimatedContainer(
              duration: animate
                  ? DesignMotion.duration(
                      context,
                      const Duration(milliseconds: 90),
                    )
                  : Duration.zero,
              width: 3,
              height: 3 + (height - 3) * level.clamp(0.0, 1.0),
              decoration: BoxDecoration(
                color: (i + .5) / levels.length <= progress ? active : idle,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
      ],
    ),
  );
}
