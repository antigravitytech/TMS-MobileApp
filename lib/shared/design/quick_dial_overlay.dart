import 'dart:math' as math;
import 'dart:ui';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import 'design_tokens.dart';
import 'tms_icons.dart';

part 'quick_dial_parts.dart';

/// The prototype's springy ease, `cubic-bezier(.34,1.56,.64,1)`.
const quickDialSpring = Cubic(.34, 1.56, .64, 1);

/// One action in the quick-add dial. [label] is already localized.
class QuickDialItem<T> {
  const QuickDialItem({
    required this.label,
    required this.icon,
    required this.color,
    required this.value,
  });
  final String label;
  final IconData icon;
  final Color color;
  final T value;
}

/// Transparent full-screen route hosting the dial. Pops with the picked value.
class QuickDialRoute<T> extends PageRoute<T> {
  QuickDialRoute({
    required this.fabRect,
    required this.eyebrow,
    required this.title,
    required this.closeLabel,
    required this.items,
    required this.duration,
    required this.reverseDuration,
  });
  final Rect fabRect;
  final String eyebrow, title, closeLabel;
  final List<QuickDialItem<T>> items;
  final Duration duration, reverseDuration;

  @override
  bool get opaque => false;
  @override
  bool get barrierDismissible => true;
  @override
  Color? get barrierColor => null;
  @override
  String? get barrierLabel => closeLabel;
  @override
  bool get maintainState => true;
  @override
  Duration get transitionDuration => duration;
  @override
  Duration get reverseTransitionDuration => reverseDuration;

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> a,
    Animation<double> b,
  ) => _QuickDialOverlay<T>(route: this, progress: a);
}

// Decorative confetti from the prototype: left, top, size, colour, shape.
const _bits = [
  (.10, .36, Size(14, 14), Color(0xff2bb3a3), 0),
  (.31, .50, Size(18, 18), Color(0xffe8c15a), 1),
  (.16, .66, Size(22, 19), Color(0xfff0a3b5), 2),
  (.77, .12, Size(10, 10), Color(0xffd2cefd), 0),
  (.44, .76, Size(26, 8), Color(0xff9184d9), 3),
];

// Arc offsets (from the FAB's right edge) so the dial curves like a fan.
const _arc = [0.0, 16, 28, 32, 28, 16, 6, 0];

class _QuickDialOverlay<T> extends StatefulWidget {
  const _QuickDialOverlay({required this.route, required this.progress});
  final QuickDialRoute<T> route;
  final Animation<double> progress;
  @override
  State<_QuickDialOverlay<T>> createState() => _QuickDialOverlayState<T>();
}

class _QuickDialOverlayState<T> extends State<_QuickDialOverlay<T>>
    with SingleTickerProviderStateMixin {
  late final _float = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 4),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!MediaQuery.disableAnimationsOf(context)) _float.repeat(count: 3);
  }

  @override
  void dispose() {
    _float.dispose();
    super.dispose();
  }

  Animation<double> _seg(
    double start,
    double end, {
    Curve curve = quickDialSpring,
  }) => CurvedAnimation(
    parent: widget.progress,
    curve: Interval(start, math.min(end, 1), curve: curve),
    reverseCurve: Interval(start * .5, math.min(end, 1), curve: Curves.easeIn),
  );

  void _pick(T value) {
    HapticFeedback.selectionClick();
    Navigator.pop(context, value);
  }

  @override
  Widget build(BuildContext context) {
    final route = widget.route, fab = route.fabRect;
    final screen = MediaQuery.sizeOf(context);
    final fade = _seg(0, .4, curve: Curves.easeOut);
    final head = _seg(.05, .65, curve: DesignMotion.curve);
    final fabAnim = _seg(0, .8);
    final top = MediaQuery.paddingOf(context).top;
    return Material(
      type: MaterialType.transparency,
      child: Stack(
        children: [
          // Blurred scrim.
          Positioned.fill(
            child: GestureDetector(
              onTap: () => Navigator.pop(context),
              child: AnimatedBuilder(
                animation: fade,
                builder: (_, _) => BackdropFilter(
                  filter: ImageFilter.blur(
                    sigmaX: 10 * fade.value,
                    sigmaY: 10 * fade.value,
                  ),
                  child: ColoredBox(
                    color: const Color(
                      0xd907080e,
                    ).withValues(alpha: .85 * fade.value.clamp(0, 1)),
                  ),
                ),
              ),
            ),
          ),
          for (final (i, (l, t, size, color, shape)) in _bits.indexed)
            Positioned(
              left: screen.width * l,
              top: screen.height * t,
              child: IgnorePointer(
                child: AnimatedBuilder(
                  animation: Listenable.merge([widget.progress, _float]),
                  builder: (_, child) {
                    final v = _seg(.06 * i, .06 * i + .7).value;
                    final bob = math.sin(
                      (_float.value + i * .17) * 2 * math.pi,
                    );
                    return Opacity(
                      opacity: v.clamp(0, 1),
                      child: Transform.translate(
                        offset: Offset(0, -4 - 4 * bob),
                        child: Transform.rotate(
                          angle: (1 - v) * -math.pi / 2 + shape * .35,
                          child: Transform.scale(scale: v, child: child),
                        ),
                      ),
                    );
                  },
                  child: _Bit(size: size, color: color, shape: shape),
                ),
              ),
            ),
          // Heading drops in.
          Positioned(
            left: 24,
            right: 24,
            top: top + 56,
            child: IgnorePointer(
              child: AnimatedBuilder(
                animation: head,
                builder: (_, child) => Opacity(
                  opacity: head.value.clamp(0, 1),
                  child: Transform.translate(
                    offset: Offset(0, -16 * (1 - head.value)),
                    child: child,
                  ),
                ),
                child: _Heading(eyebrow: route.eyebrow, title: route.title),
              ),
            ),
          ),
          // Actions burst out of the FAB.
          Positioned(
            right: screen.width - fab.right,
            bottom: screen.height - fab.top + 14,
            top: top + 190,
            child: SingleChildScrollView(
              reverse: true,
              clipBehavior: Clip.none,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                mainAxisSize: MainAxisSize.min,
                spacing: 10,
                children: [
                  for (var k = route.items.length - 1; k >= 0; k--)
                    _DialAction<T>(
                      item: route.items[k],
                      arc: _arc[k % _arc.length].toDouble(),
                      tilt: k.isEven ? -.07 : .07,
                      fromFab: Offset(
                        _arc[k % _arc.length].toDouble() - 2,
                        (k + 1) * 66.0 + 14,
                      ),
                      progress: _seg(.04 + k * .065, .66 + k * .065),
                      onTap: _pick,
                    ),
                ],
              ),
            ),
          ),
          // The FAB turns white and its + spins into ×.
          Positioned.fromRect(
            rect: fab,
            child: AnimatedBuilder(
              animation: fabAnim,
              builder: (_, _) {
                final v = fabAnim.value;
                final wob = math.sin(v.clamp(0, 1) * math.pi * 2) * .1;
                return Transform.scale(
                  scale: 1 - wob.abs() * 1.4 + (v - v.clamp(0, 1)) * .4,
                  child: Transform.rotate(
                    angle: -wob,
                    child: _CloseButton(
                      label: route.closeLabel,
                      progress: v,
                      onTap: () => Navigator.pop(context),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
