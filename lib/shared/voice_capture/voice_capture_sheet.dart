import 'dart:math' as math;

import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../design/design_tokens.dart';
import '../design/design_widgets.dart';
import '../design/tms_icons.dart';
import 'voice_capture_controller.dart';

/// Translation keys for the copy a voice capture sheet shows.
typedef VoiceCaptureCopy = ({
  String title,
  String prompt,
  String finishing,
  String unavailable,
  String failed,
});

/// Opens the listening sheet and resolves with the recognized words, or
/// `null` when the user cancels.
Future<String?> showVoiceCapture(
  BuildContext context, {
  required VoiceCaptureCopy copy,
  bool dictation = false,
}) => designSheet<String>(
  context,
  title: context.tr(copy.title),
  builder: (_) => VoiceCaptureSheet(copy: copy, dictation: dictation),
);

class VoiceCaptureSheet extends ConsumerStatefulWidget {
  const VoiceCaptureSheet({
    super.key,
    required this.copy,
    this.dictation = false,
    this.onComplete,
  });

  final VoiceCaptureCopy copy;
  final bool dictation;

  /// Receives the recognized words instead of the sheet closing with them,
  /// for a sheet that goes on to use them.
  final ValueChanged<String>? onComplete;

  @override
  ConsumerState<VoiceCaptureSheet> createState() => VoiceCaptureSheetState();
}

class VoiceCaptureSheetState extends ConsumerState<VoiceCaptureSheet>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && ModalRoute.isCurrentOf(context) == true) {
        ref
            .read(voiceCaptureProvider.notifier)
            .start(dictation: widget.dictation);
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.paused ||
        ModalRoute.isCurrentOf(context) != true) {
      return;
    }
    final phase = ref.read(voiceCaptureProvider).phase;
    // The system permission prompt can temporarily pause the app.
    if (phase == VoiceCapturePhase.listening ||
        phase == VoiceCapturePhase.finishing) {
      Navigator.of(context).pop();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final voice = ref.watch(voiceCaptureProvider);
    final actions = ref.read(voiceCaptureProvider.notifier);
    ref.listen(voiceCaptureProvider.select((value) => value.phase), (_, phase) {
      if (phase == VoiceCapturePhase.complete &&
          ModalRoute.isCurrentOf(context) == true) {
        final words = ref.read(voiceCaptureProvider).transcript;
        if (widget.onComplete case final complete?) {
          complete(words);
        } else {
          Navigator.of(context).pop(words);
        }
      }
    });

    final listening = voice.phase == VoiceCapturePhase.listening;
    final retry = const {
      VoiceCapturePhase.empty,
      VoiceCapturePhase.failed,
      VoiceCapturePhase.unavailable,
    }.contains(voice.phase);
    final copy = widget.copy;
    final label = switch (voice.phase) {
      VoiceCapturePhase.starting => 'search.voice_starting',
      VoiceCapturePhase.listening => 'search.voice_listening',
      VoiceCapturePhase.finishing ||
      VoiceCapturePhase.complete => copy.finishing,
      VoiceCapturePhase.empty => 'search.voice_empty',
      VoiceCapturePhase.unavailable => copy.unavailable,
      VoiceCapturePhase.failed => copy.failed,
    };

    return Column(
      mainAxisSize: MainAxisSize.min,
      spacing: 14,
      children: [
        _ListeningOrb(active: listening, level: voice.level),
        Semantics(
          liveRegion: true,
          child: Text(
            context.tr(label),
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleMedium,
          ),
        ),
        if (!retry)
          Text(
            voice.transcript.isEmpty
                ? context.tr(copy.prompt)
                : voice.transcript,
            textAlign: TextAlign.center,
            maxLines: 4,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: context.muted),
          ),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          spacing: 12,
          children: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(context.tr('search.cancel')),
            ),
            if (retry)
              FilledButton(
                onPressed: () => actions.start(dictation: widget.dictation),
                child: Text(context.tr('workspaces.try_again')),
              )
            else if (listening)
              FilledButton(
                onPressed: actions.stop,
                child: Text(context.tr('search.voice_done')),
              ),
          ],
        ),
      ],
    );
  }
}

class _ListeningOrb extends StatefulWidget {
  const _ListeningOrb({required this.active, required this.level});

  final bool active;
  final double level;

  @override
  State<_ListeningOrb> createState() => _ListeningOrbState();
}

class _ListeningOrbState extends State<_ListeningOrb>
    with SingleTickerProviderStateMixin {
  late final _motion = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1500),
  );

  void _syncAnimation() {
    if (widget.active && !MediaQuery.disableAnimationsOf(context)) {
      if (!_motion.isAnimating) _motion.repeat();
    } else {
      _motion.stop();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncAnimation();
  }

  @override
  void didUpdateWidget(covariant _ListeningOrb oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.active != widget.active) _syncAnimation();
  }

  @override
  void dispose() {
    _motion.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(end: widget.active ? widget.level : 0.0),
    duration: DesignMotion.duration(context, const Duration(milliseconds: 120)),
    curve: Curves.easeOut,
    builder: (context, level, child) => SizedBox(
      width: 240,
      height: 124,
      child: CustomPaint(
        painter: _ListeningWaves(
          motion: _motion,
          level: level,
          active: widget.active,
          color: context.lavender,
        ),
        child: child,
      ),
    ),
    child: Center(
      child: Container(
        width: 66,
        height: 66,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xffab98f5), Color(0xff6444bf)],
          ),
          boxShadow: [
            BoxShadow(
              color: DesignColor.purple.withValues(alpha: .4),
              blurRadius: 24,
            ),
          ],
        ),
        child: const Icon(TmsIcons.microphone, color: Colors.white, size: 27),
      ),
    ),
  );
}

class _ListeningWaves extends CustomPainter {
  _ListeningWaves({
    required this.motion,
    required this.level,
    required this.active,
    required this.color,
  }) : super(repaint: motion);

  final Animation<double> motion;
  final double level;
  final bool active;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final paint = Paint()..strokeCap = StrokeCap.round;
    final time = active ? motion.value : 0.0;
    for (var ring = 0; ring < 3; ring++) {
      final progress = (time + ring / 3) % 1;
      paint
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..color = color.withValues(alpha: (.08 + level * .24) * (1 - progress));
      canvas.drawCircle(center, 35 + progress * (20 + level * 6), paint);
    }
    paint
      ..style = PaintingStyle.fill
      ..strokeWidth = 3;
    for (var i = 0; i < 6; i++) {
      final wave = .5 + .5 * math.sin(2 * math.pi * time - i * .92);
      final height = 3 + (active ? (4 + level * 24) * wave : 0);
      final distance = (53.0 + i * 10) * size.width / 240;
      paint.color = color.withValues(alpha: .64 - i * .065);
      for (final direction in [-1, 1]) {
        final x = center.dx + distance * direction;
        canvas.drawLine(
          Offset(x, center.dy - height / 2),
          Offset(x, center.dy + height / 2),
          paint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_ListeningWaves oldDelegate) =>
      oldDelegate.level != level ||
      oldDelegate.active != active ||
      oldDelegate.color != color;
}
