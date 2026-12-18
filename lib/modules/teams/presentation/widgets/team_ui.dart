import 'package:material_ui/material_ui.dart';

import '../../../../shared/design/design_tokens.dart';
import '../../../../shared/design/tms_icons.dart';
import '../../../../shared/widgets/tms_avatar.dart';

/// A team's colour, from its `#rrggbb` code.
Color teamColor(String hex) => Color(
  int.tryParse('ff${hex.replaceFirst('#', '')}', radix: 16) ?? 0xff6658c0,
);

/// The people glyph on a tile of the team's colour.
class TeamIcon extends StatelessWidget {
  const TeamIcon({super.key, required this.color, this.size = 44});
  final Color color;
  final double size;
  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      color: color.withValues(alpha: .18),
      borderRadius: BorderRadius.circular(size * .3),
    ),
    child: Icon(TmsIcons.people, color: color, size: size * .48),
  );
}

/// Overlapping avatars, with a count for the rest.
class AvatarStack extends StatelessWidget {
  const AvatarStack({
    super.key,
    required this.names,
    this.photos = const [],
    this.max = 6,
    this.size = 30,
  });
  final List<String> names;

  /// Profile photos in the same order as [names]; null where there's none.
  final List<String?> photos;
  final int max;
  final double size;

  @override
  Widget build(BuildContext context) {
    final shown = names.take(max).toList();
    final more = names.length - shown.length;
    Widget ring(Widget child) => Container(
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(color: context.panel, shape: BoxShape.circle),
      child: child,
    );
    return SizedBox(
      height: size + 4,
      child: Stack(
        children: [
          for (final (i, name) in shown.indexed)
            Positioned(
              left: i * (size * .72),
              child: ring(
                TmsAvatar(
                  name: name,
                  photo: i < photos.length ? photos[i] : null,
                  size: size,
                ),
              ),
            ),
          if (more > 0)
            Positioned(
              left: shown.length * (size * .72),
              child: ring(
                CircleAvatar(
                  radius: size / 2,
                  backgroundColor: context.raised,
                  child: Text(
                    '+$more',
                    style: TextStyle(
                      fontSize: size * .34,
                      fontWeight: FontWeight.w700,
                      color: context.foreground,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
