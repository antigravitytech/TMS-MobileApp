import 'package:material_ui/material_ui.dart';

import '../design/design_tokens.dart';
import '../design/design_widgets.dart';
import '../design/tms_icons.dart';

/// One choice in [showTmsOptionSheet].
typedef TmsOption<T> = ({T value, String label});

/// Lets the user pick one of [options] from a bottom sheet, with the current
/// choice ticked. Use it behind a filter or sort chip instead of stepping to
/// the next value on each tap. Returns null when dismissed.
Future<T?> showTmsOptionSheet<T>(
  BuildContext context, {
  required String title,
  required List<TmsOption<T>> options,
  required T selected,
}) => designSheet<T>(
  context,
  title: title,
  builder: (sheet) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final option in options)
        _OptionRow(
          label: option.label,
          selected: option.value == selected,
          onTap: () => Navigator.pop(sheet, option.value),
        ),
    ],
  ),
);

class _OptionRow extends StatelessWidget {
  const _OptionRow({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    selected: selected,
    button: true,
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        constraints: const BoxConstraints(minHeight: 52),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: selected
              ? DesignColor.purple.withValues(alpha: .12)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          spacing: DesignSpace.item,
          children: [
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  color: selected ? context.lavender : context.foreground,
                ),
              ),
            ),
            if (selected)
              Icon(TmsIcons.check, size: 18, color: context.lavender),
          ],
        ),
      ),
    ),
  );
}
