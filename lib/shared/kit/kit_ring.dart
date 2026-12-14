import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../design/design_tokens.dart';
import 'kit.dart';

/// `.ring2` progress ring with a centred label.
class KitRing extends StatelessWidget {
  const KitRing({
    super.key,
    required this.value,
    required this.label,
    this.size = 84,
    this.color = KitColor.done,
    this.track,
    this.inner,
  });
  final double value, size;
  final String label;
  final Color color;
  final Color? track, inner;
  @override
  Widget build(BuildContext c) => TweenAnimationBuilder<double>(
    tween: Tween(end: value.clamp(0, 1)),
    duration: const Duration(milliseconds: 600),
    curve: DesignMotion.curve,
    builder: (_, v, _) => CustomPaint(
      painter: _RingPainter(
        v,
        color,
        track ?? (c.dark ? const Color(0xff3f424d) : const Color(0xffd5d8e6)),
      ),
      child: SizedBox.square(
        dimension: size,
        child: Center(
          child: Container(
            width: size * .78,
            height: size * .78,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: inner ?? c.panel,
            ),
            child: Text(
              label,
              style: TextStyle(
                fontSize: size < 70 ? 14 : 17,
                fontWeight: FontWeight.w700,
                color: inner == null ? null : const Color(0xfff3f5fe),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

class _RingPainter extends CustomPainter {
  const _RingPainter(this.value, this.color, this.track);
  final double value;
  final Color color, track;
  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawOval(rect, Paint()..color = track);
    canvas.drawArc(
      rect,
      -math.pi / 2,
      math.pi * 2 * value,
      true,
      Paint()..color = color,
    );
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.value != value || old.color != color || old.track != track;
}
