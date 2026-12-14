import 'package:material_ui/material_ui.dart';

/// A compact icon action for rows and cards, such as remove on a list item:
/// a fixed square with a round ink splash and a tooltip, without the
/// padding and 48px minimum an [IconButton] adds.
class TmsIconAction extends StatelessWidget {
  const TmsIconAction({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.size = 32,
    this.iconSize = 17,
    this.color,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onTap;
  final double size, iconSize;
  final Color? color;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: tooltip,
    child: Semantics(
      button: true,
      enabled: onTap != null,
      label: tooltip,
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: SizedBox.square(
          dimension: size,
          child: Icon(
            icon,
            size: iconSize,
            color: onTap == null ? Theme.of(context).disabledColor : color,
          ),
        ),
      ),
    ),
  );
}
