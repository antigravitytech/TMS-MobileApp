import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../design/design_tokens.dart';
import '../design/tms_icons.dart';

/// The purple check tile inside a progress ring with a slowly turning dashed
/// halo, as on the "Building your space" page.
class BuildRing extends StatelessWidget {
  const BuildRing({super.key, required this.progress, required this.turn});

  /// Filled share of the ring, from 0 to 1.
  final double progress;

  /// Rotation of the dashed halo, in turns.
  final double turn;

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: _BuildRingPainter(progress, turn, context.raised, context.outline),
    child: SizedBox.square(
      dimension: 150,
      child: Center(
        child: Container(
          width: 72,
          height: 72,
          decoration: BoxDecoration(
            color: DesignColor.purple,
            borderRadius: BorderRadius.circular(24),
            boxShadow: const [
              BoxShadow(
                color: Color(0x779184d9),
                blurRadius: 40,
                offset: Offset(0, 20),
                spreadRadius: -16,
              ),
            ],
          ),
          child: const Icon(TmsIcons.check, color: DesignColor.ink, size: 36),
        ),
      ),
    ),
  );
}

/// One row of a build checklist: done, in progress or waiting.
class BuildStep extends StatelessWidget {
  const BuildStep({super.key, required this.label, required this.state});
  final String label;

  /// Negative while waiting, zero while in progress, positive once done.
  final int state;

  @override
  Widget build(BuildContext context) => AnimatedOpacity(
    duration: const Duration(milliseconds: 400),
    opacity: state < 0 ? 0.45 : 1,
    child: Container(
      height: 52,
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        color: context.panel,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: context.outline),
      ),
      child: Row(
        spacing: 12,
        children: [
          SizedBox.square(
            dimension: 26,
            child: state == 0
                ? const Padding(
                    padding: EdgeInsets.all(2),
                    child: CircularProgressIndicator(
                      strokeWidth: 2.5,
                      color: DesignColor.purple,
                    ),
                  )
                : Icon(
                    state > 0 ? TmsIcons.checkCircleFilled : TmsIcons.circle,
                    color: state > 0 ? DesignColor.purple : context.muted,
                  ),
          ),
          Flexible(
            child: Text(
              label,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    ),
  );
}

class _BuildRingPainter extends CustomPainter {
  const _BuildRingPainter(this.progress, this.turn, this.track, this.dash);
  final double progress, turn;
  final Color track, dash;
  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final pen = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 14
      ..color = track;
    canvas.drawCircle(center, 68, pen);
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: 68),
      -math.pi / 2,
      2 * math.pi * progress,
      false,
      pen..color = DesignColor.purple,
    );
    pen
      ..color = dash
      ..strokeWidth = 2;
    for (var i = 0; i < 74; i++) {
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: 88),
        2 * math.pi * (i / 74 + turn),
        math.pi / 74,
        false,
        pen,
      );
    }
  }

  @override
  bool shouldRepaint(_BuildRingPainter old) =>
      old.progress != progress ||
      old.turn != turn ||
      old.track != track ||
      old.dash != dash;
}
