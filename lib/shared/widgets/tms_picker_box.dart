import 'package:material_ui/material_ui.dart';

import '../design/design_tokens.dart';

/// A field-shaped box that opens a date or time picker: an icon and the
/// chosen value, in the same filled, outlined style as [TmsTextField].
class TmsPickerBox extends StatelessWidget {
  const TmsPickerBox({
    super.key,
    required this.icon,
    required this.text,
    required this.onTap,
  });
  final IconData icon;
  final String text;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Material(
    color: context.panel,
    borderRadius: BorderRadius.circular(15),
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(15),
      child: Container(
        height: 54,
        padding: const EdgeInsets.symmetric(horizontal: 14),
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
          ],
        ),
      ),
    ),
  );
}
