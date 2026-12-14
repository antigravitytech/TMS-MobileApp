part of 'quick_dial_overlay.dart';

class _Heading extends StatelessWidget {
  const _Heading({required this.eyebrow, required this.title});
  final String eyebrow, title;
  @override
  Widget build(BuildContext context) {
    // The gradient falls on the word marked *like this*, else the last.
    final marked = RegExp(r'\*([^*]+)\*').firstMatch(title);
    final cut = title.trimRight().lastIndexOf(' ');
    final lead = marked != null
        ? title.substring(0, marked.start)
        : cut < 0
        ? ''
        : title.substring(0, cut + 1);
    final last = marked?[1] ?? (cut < 0 ? title : title.substring(cut + 1));
    final rest = marked == null ? '' : title.substring(marked.end);
    const style = TextStyle(
      fontSize: 38,
      height: 1.02,
      letterSpacing: -1.3,
      fontWeight: FontWeight.w800,
      color: Color(0xfff3f5fe),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 10,
      children: [
        Text(
          eyebrow.toUpperCase(),
          style: const TextStyle(
            color: Color(0xffd2cefd),
            fontSize: 12,
            letterSpacing: 1,
            fontWeight: FontWeight.w700,
          ),
        ),
        Text.rich(
          TextSpan(
            children: [
              TextSpan(text: lead),
              WidgetSpan(
                alignment: PlaceholderAlignment.baseline,
                baseline: TextBaseline.alphabetic,
                child: ShaderMask(
                  blendMode: BlendMode.srcIn,
                  shaderCallback: (r) => const LinearGradient(
                    colors: [Color(0xffb3a8f2), Color(0xff5fd3c4)],
                  ).createShader(r),
                  child: Text(last, style: style),
                ),
              ),
              if (rest.isNotEmpty) TextSpan(text: rest),
            ],
          ),
          style: style,
        ),
      ],
    );
  }
}

class _DialAction<T> extends StatefulWidget {
  const _DialAction({
    required this.item,
    required this.arc,
    required this.tilt,
    required this.fromFab,
    required this.progress,
    required this.onTap,
  });
  final QuickDialItem<T> item;
  final double arc, tilt;
  final Offset fromFab;
  final Animation<double> progress;
  final ValueChanged<T> onTap;
  @override
  State<_DialAction<T>> createState() => _DialActionState<T>();
}

class _DialActionState<T> extends State<_DialAction<T>> {
  bool _down = false;
  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    return Padding(
      padding: EdgeInsets.only(right: widget.arc),
      child: AnimatedBuilder(
        animation: widget.progress,
        builder: (_, child) {
          final v = widget.progress.value;
          return Opacity(
            opacity: v.clamp(0, 1),
            child: Transform.translate(
              offset: widget.fromFab * (1 - v),
              child: child,
            ),
          );
        },
        child: Semantics(
          button: true,
          label: item.label,
          excludeSemantics: true,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapDown: (_) => setState(() => _down = true),
            onTapCancel: () => setState(() => _down = false),
            onTapUp: (_) => setState(() => _down = false),
            onTap: () => widget.onTap(item.value),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              spacing: 12,
              children: [
                AnimatedBuilder(
                  animation: widget.progress,
                  builder: (_, child) {
                    final v = widget.progress.value;
                    return Transform.translate(
                      offset: Offset(24 * (1 - v), 0),
                      child: Transform.scale(
                        scale: .7 + .3 * v,
                        alignment: Alignment.centerRight,
                        child: child,
                      ),
                    );
                  },
                  child: Container(
                    height: 34,
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: const Color(0xfff3f5fe),
                      borderRadius: BorderRadius.circular(12),
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0xcc000000),
                          offset: Offset(0, 10),
                          blurRadius: 20,
                          spreadRadius: -8,
                        ),
                      ],
                    ),
                    child: Text(
                      item.label,
                      style: const TextStyle(
                        color: DesignColor.ink,
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
                AnimatedBuilder(
                  animation: widget.progress,
                  builder: (_, child) {
                    final v = widget.progress.value;
                    return Transform.rotate(
                      angle:
                          (1 - v) * -140 * math.pi / 180 +
                          (_down ? 0 : widget.tilt),
                      child: Transform.scale(
                        scale: .15 + .85 * v,
                        child: child,
                      ),
                    );
                  },
                  child: AnimatedScale(
                    scale: _down ? .88 : 1,
                    duration: DesignMotion.fast,
                    curve: quickDialSpring,
                    child: Container(
                      width: 56,
                      height: 56,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(20),
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          stops: const [0, .08, .92, 1],
                          colors: [
                            Color.alphaBlend(
                              const Color(0x80ffffff),
                              item.color,
                            ),
                            item.color,
                            item.color,
                            Color.alphaBlend(
                              const Color(0x2e000000),
                              item.color,
                            ),
                          ],
                        ),
                        boxShadow: const [
                          BoxShadow(
                            color: Color(0xcc000000),
                            offset: Offset(0, 12),
                            blurRadius: 24,
                            spreadRadius: -8,
                          ),
                        ],
                      ),
                      child: Icon(item.icon, color: DesignColor.ink, size: 24),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CloseButton extends StatelessWidget {
  const _CloseButton({
    required this.label,
    required this.progress,
    required this.onTap,
  });
  final String label;
  final double progress;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final p = progress.clamp(0.0, 1.0);
    return Tooltip(
      message: label,
      child: GestureDetector(
        onTap: onTap,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: DesignColor.purple,
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(
                color: const Color(0x1ff3f5fe).withValues(alpha: .12 * p),
                spreadRadius: 8 * p,
              ),
              const BoxShadow(
                color: Color(0x99000000),
                offset: Offset(0, 14),
                blurRadius: 30,
                spreadRadius: -6,
              ),
            ],
          ),
          child: Center(
            child: Transform.rotate(
              angle: progress * 135 * math.pi / 180,
              child: const Icon(TmsIcons.add, size: 26, color: DesignColor.ink),
            ),
          ),
        ),
      ),
    );
  }
}

class _Bit extends StatelessWidget {
  const _Bit({required this.size, required this.color, required this.shape});
  final Size size;
  final Color color;
  final int shape;
  @override
  Widget build(BuildContext context) => shape == 2
      ? CustomPaint(size: size, painter: _Triangle(color))
      : Container(
          width: size.width,
          height: size.height,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(
              shape == 0 ? size.width : (shape == 1 ? 5 : 4),
            ),
          ),
        );
}

class _Triangle extends CustomPainter {
  const _Triangle(this.color);
  final Color color;
  @override
  void paint(Canvas canvas, Size size) => canvas.drawPath(
    Path()
      ..moveTo(size.width / 2, 0)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close(),
    Paint()..color = color,
  );
  @override
  bool shouldRepaint(_Triangle old) => old.color != color;
}
