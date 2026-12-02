part of 'app_lock_screen.dart';

/// Ripples, a turning gradient ring and a scan line over the icon.
class _Emblem extends StatelessWidget {
  const _Emblem({
    required this.loop,
    required this.busy,
    required this.failed,
    this.onTap,
  });

  final Animation<double> loop;
  final bool busy, failed;
  final VoidCallback? onTap;

  static const size = 196.0;
  static const core = 104.0;

  @override
  Widget build(BuildContext context) {
    final accent = failed ? DesignColor.red : DesignColor.purple;
    return Semantics(
      button: true,
      label: context.tr('settings.biometrics.emblem_hint'),
      child: GestureDetector(
        onTap: onTap,
        child: SizedBox.square(
          dimension: size,
          child: AnimatedBuilder(
            animation: loop,
            builder: (context, _) {
              final t = loop.value;
              return Stack(
                alignment: Alignment.center,
                children: [
                  CustomPaint(
                    size: const Size.square(size),
                    painter: _RipplePainter(
                      progress: t,
                      color: accent,
                      speed: busy ? 2 : 1,
                    ),
                  ),
                  Transform.rotate(
                    angle: t * math.pi * 2 * (busy ? 4 : 1),
                    child: CustomPaint(
                      size: const Size.square(core + 50),
                      painter: _ArcPainter(
                        color: accent,
                        track: context.outline,
                      ),
                    ),
                  ),
                  AnimatedContainer(
                    duration: DesignMotion.duration(context, DesignMotion.page),
                    width: core,
                    height: core,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(34),
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [accent.withValues(alpha: .28), context.panel],
                      ),
                      border: Border.all(color: accent.withValues(alpha: .45)),
                      boxShadow: [
                        BoxShadow(
                          color: accent.withValues(
                            alpha: .18 + .14 * math.sin(t * math.pi * 4).abs(),
                          ),
                          blurRadius: 36,
                          spreadRadius: 2,
                        ),
                      ],
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(33),
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          Icon(
                            failed ? TmsIcons.warning : TmsIcons.fingerprint,
                            size: 46,
                            color: failed ? DesignColor.red : context.lavender,
                          ),
                          if (!failed) _ScanLine(t: t, color: accent),
                        ],
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

/// A soft bar sweeping down and back over the icon.
class _ScanLine extends StatelessWidget {
  const _ScanLine({required this.t, required this.color});
  final double t;
  final Color color;

  @override
  Widget build(BuildContext context) {
    // Three sweeps per loop, eased at each end.
    final phase = (t * 3) % 1;
    final y = Curves.easeInOut.transform(
      phase < .5 ? phase * 2 : 2 - phase * 2,
    );
    return Align(
      alignment: Alignment(0, -1 + 2 * y),
      child: Container(
        height: 2,
        margin: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [
              color.withValues(alpha: 0),
              color.withValues(alpha: .9),
              color.withValues(alpha: 0),
            ],
          ),
          boxShadow: [
            BoxShadow(color: color.withValues(alpha: .6), blurRadius: 10),
          ],
        ),
      ),
    );
  }
}

class _RipplePainter extends CustomPainter {
  const _RipplePainter({
    required this.progress,
    required this.color,
    required this.speed,
  });

  final double progress, speed;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final max = size.width / 2;
    const min = 58.0;
    for (var i = 0; i < 3; i++) {
      final p = (progress * 2 * speed + i / 3) % 1;
      final radius = min + (max - min) * Curves.easeOut.transform(p);
      canvas.drawCircle(
        center,
        radius,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.4
          ..color = color.withValues(alpha: .45 * (1 - p)),
      );
    }
  }

  @override
  bool shouldRepaint(_RipplePainter old) =>
      old.progress != progress || old.color != color || old.speed != speed;
}

/// A faint track with a bright arc that fades along its length.
class _ArcPainter extends CustomPainter {
  const _ArcPainter({required this.color, required this.track});
  final Color color, track;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final ring = rect.deflate(2);
    canvas.drawOval(
      ring,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = track,
    );
    canvas.drawArc(
      ring,
      0,
      math.pi * 1.2,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round
        ..shader = SweepGradient(
          endAngle: math.pi * 1.2,
          colors: [color.withValues(alpha: 0), color],
        ).createShader(rect),
    );
  }

  @override
  bool shouldRepaint(_ArcPainter old) =>
      old.color != color || old.track != track;
}

/// Two blurred glows drifting behind the content.
class _Glows extends StatelessWidget {
  const _Glows({required this.loop, required this.accent});
  final Animation<double> loop;
  final Color accent;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: AnimatedBuilder(
      animation: loop,
      builder: (context, _) {
        final a = loop.value * math.pi * 2;
        Widget glow(Color color, Alignment at, double size) => Align(
          alignment: at,
          child: Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(
                colors: [
                  color.withValues(alpha: .22),
                  color.withValues(alpha: 0),
                ],
              ),
            ),
          ),
        );
        return Stack(
          children: [
            glow(
              accent,
              Alignment(-.6 + .25 * math.sin(a), -.75 + .1 * math.cos(a)),
              420,
            ),
            glow(
              DesignColor.teal,
              Alignment(.7 + .2 * math.cos(a), .85 + .08 * math.sin(a)),
              360,
            ),
          ],
        );
      },
    ),
  );
}
