import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';

import '../design/design_tokens.dart';

/// The app's pill for tabs, filters and status counts.
///
/// - Unselected: a dark panel fill with a soft outline.
/// - Selected: a purple-tinted fill with a purple outline and bold text.
/// - With a [color]: tinted in that colour, with its text and outline in that
///   colour, as on Home's "due today" and "overdue" chips. [dot] adds a small
///   dot in the same colour before the label.
///
/// Use [TmsChipRow] for a scrolling row of them.
class TmsChip extends StatelessWidget {
  const TmsChip({
    super.key,
    required this.label,
    this.selected = false,
    this.onTap,
    this.color,
    this.dot = false,
    this.icon,
    this.leading,
    this.trailingIcon,
    this.count,
    this.compact = false,
  });

  final String label;
  final bool selected, dot, compact;
  final VoidCallback? onTap;
  final Color? color;
  final IconData? icon, trailingIcon;

  /// A widget before the label, such as an avatar.
  final Widget? leading;

  /// A small count badge after the label.
  final int? count;

  @override
  Widget build(BuildContext context) {
    final accent = color ?? DesignColor.purple;
    final tinted = selected || color != null;
    final fill = tinted
        ? accent.withValues(alpha: selected ? .24 : .12)
        : context.panel;
    final border = selected
        ? accent
        : color?.withValues(alpha: .4) ?? context.outline;
    final text = color != null && !selected
        ? accent
        : selected
        ? context.foreground
        : context.foreground.withValues(alpha: .82);
    final radius = BorderRadius.circular(30);
    return Semantics(
      selected: onTap != null ? selected : null,
      button: onTap != null,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: onTap,
          borderRadius: radius,
          child: AnimatedContainer(
            duration: DesignMotion.duration(context, DesignMotion.fast),
            curve: DesignMotion.curve,
            constraints: BoxConstraints(minHeight: compact ? 32 : 40),
            padding: EdgeInsets.symmetric(horizontal: compact ? 12 : 16),
            decoration: BoxDecoration(
              color: fill,
              border: Border.all(color: border, width: selected ? 1.4 : 1),
              borderRadius: radius,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              spacing: 7,
              children: [
                if (dot)
                  SizedBox.square(
                    dimension: 6,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: accent,
                      ),
                    ),
                  ),
                ?leading,
                if (icon != null) Icon(icon, size: 15, color: text),
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: compact ? 12.5 : 13.5,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                      letterSpacing: 0,
                      color: text,
                    ),
                  ),
                ),
                if (trailingIcon != null)
                  Icon(trailingIcon, size: 15, color: text),
                if (count != null)
                  Container(
                    constraints: const BoxConstraints(minWidth: 18),
                    height: 18,
                    padding: const EdgeInsets.symmetric(horizontal: 5),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: selected
                          ? accent.withValues(alpha: .35)
                          : context.raised,
                      borderRadius: BorderRadius.circular(9),
                    ),
                    child: Text(
                      NumberFormat.decimalPattern(
                        context.locale.toString(),
                      ).format(count),
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: context.foreground,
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

/// A horizontally scrolling row of [TmsChip]s, padded to the page edge.
class TmsChipRow extends StatelessWidget {
  const TmsChipRow({super.key, required this.children, this.padding = 20});
  final List<Widget> children;
  final double padding;
  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    padding: EdgeInsets.symmetric(horizontal: padding, vertical: 1),
    child: Row(spacing: 8, children: children),
  );
}
