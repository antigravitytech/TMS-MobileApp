part of 'design_widgets.dart';

/// The prototype's entrance effects (`.rise`, `.slideL`, `.pop`).
enum DesignRiseStyle {
  /// Fades in while rising 14px, over 550ms.
  rise,

  /// Fades in while sliding 30px from the right, over 450ms: a new step.
  slideLeft,

  /// Fades in while scaling 0.5 → 1.08 → 1, over 500ms.
  pop,
}

/// Plays a prototype entrance once when first shown. [order] staggers it
/// like the prototype's `.d1`–`.d6` classes, 60ms apart. Motion is skipped
/// when the system asks for reduced animations.
class DesignRise extends StatefulWidget {
  const DesignRise({
    super.key,
    this.order = 0,
    this.style = DesignRiseStyle.rise,
    required this.child,
  });

  final int order;
  final DesignRiseStyle style;
  final Widget child;

  /// The prototype's stagger step (`.d1` = 60ms).
  static const step = Duration(milliseconds: 60);

  @override
  State<DesignRise> createState() => _DesignRiseState();
}

class _DesignRiseState extends State<DesignRise>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: switch (widget.style) {
      DesignRiseStyle.rise => const Duration(milliseconds: 550),
      DesignRiseStyle.slideLeft => const Duration(milliseconds: 450),
      DesignRiseStyle.pop => const Duration(milliseconds: 500),
    },
  );
  Timer? _delay;
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.value = 1;
      return;
    }
    final wait = DesignRise.step * widget.order.clamp(0, 6);
    if (wait == Duration.zero) {
      _controller.forward();
    } else {
      _delay = Timer(wait, () {
        if (mounted) _controller.forward();
      });
    }
  }

  @override
  void dispose() {
    _delay?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _controller,
    child: widget.child,
    builder: (context, child) {
      final t = DesignMotion.curve.transform(_controller.value);
      return switch (widget.style) {
        DesignRiseStyle.rise => Opacity(
          opacity: t,
          child: Transform.translate(
            offset: Offset(0, 14 * (1 - t)),
            child: child,
          ),
        ),
        DesignRiseStyle.slideLeft => Opacity(
          opacity: t,
          child: Transform.translate(
            offset: Offset(30 * (1 - t), 0),
            child: child,
          ),
        ),
        DesignRiseStyle.pop => Opacity(
          // Opacity is reached by 60%, as the scale overshoots.
          opacity: (t / .6).clamp(0, 1),
          child: Transform.scale(scale: _popScale(t), child: child),
        ),
      };
    },
  );

  /// 0.5 → 1.08 at 60% → 1, as in the prototype's `pop` keyframes.
  static double _popScale(double t) =>
      t < .6 ? .5 + (1.08 - .5) * (t / .6) : 1.08 - .08 * ((t - .6) / .4);
}
