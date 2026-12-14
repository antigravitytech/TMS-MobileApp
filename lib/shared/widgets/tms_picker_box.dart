import 'package:material_ui/material_ui.dart';

import '../design/design_tokens.dart';
import '../design/tms_icons.dart';

/// A field-shaped box that opens a date or time picker: an icon and the
/// chosen value, in the same filled, outlined style as [TmsTextField].
class TmsPickerBox extends StatelessWidget {
  const TmsPickerBox({
    super.key,
    required this.icon,
    required this.text,
    required this.onTap,
    this.onClear,
    this.clearLabel,
  });
  final IconData icon;
  final String text;
  final VoidCallback onTap;

  /// Shows a clear button at the end when set, labelled [clearLabel].
  final VoidCallback? onClear;
  final String? clearLabel;
  @override
  Widget build(BuildContext context) => Material(
    color: context.panel,
    borderRadius: BorderRadius.circular(15),
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(15),
      child: Container(
        height: 54,
        padding: EdgeInsetsDirectional.only(
          start: 14,
          end: onClear == null ? 14 : 4,
        ),
        decoration: BoxDecoration(
          border: Border.all(color: context.outline),
          borderRadius: BorderRadius.circular(15),
        ),
        child: Row(
          spacing: 10,
          children: [
            Icon(icon, size: 18, color: context.lavender),
            Expanded(
              child: Text(
                text,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            if (onClear case final clear?)
              IconButton(
                onPressed: clear,
                tooltip: clearLabel,
                visualDensity: VisualDensity.compact,
                icon: Icon(TmsIcons.close, size: 18, color: context.muted),
              ),
          ],
        ),
      ),
    ),
  );
}
