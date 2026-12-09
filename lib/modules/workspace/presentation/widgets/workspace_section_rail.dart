import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../../shared/design/design_tokens.dart';

class WorkspaceContentTransition extends StatelessWidget {
  const WorkspaceContentTransition({
    super.key,
    required this.identity,
    required this.child,
  });
  final Object identity;
  final Widget child;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    key: ValueKey(identity),
    tween: Tween(begin: 0, end: 1),
    duration: DesignMotion.duration(context, DesignMotion.object),
    curve: DesignMotion.curve,
    child: child,
    builder: (_, v, child) => Opacity(
      opacity: v,
      child: Transform.translate(offset: Offset((1 - v) * 30, 0), child: child),
    ),
  );
}

/// The mobile selection glyph contracts, tilts, then settles into place.
class WorkspaceSelectionIcon extends StatelessWidget {
  const WorkspaceSelectionIcon({
    super.key,
    required this.icon,
    required this.color,
  });
  final IconData icon;
  final Color color;
  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: 0, end: 1),
    duration: DesignMotion.duration(context, DesignMotion.object),
    child: Icon(icon, color: color),
    builder: (_, v, child) => Transform.rotate(
      angle: .09 * math.sin(v * 2 * math.pi) * (1 - v),
      child: Transform.scale(
        scale: 1 - .18 * math.sin(v * 2 * math.pi) * (1 - v),
        child: child,
      ),
    ),
  );
}
