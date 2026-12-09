import 'package:material_ui/material_ui.dart';

import '../design/design_tokens.dart';
import '../design/setup_controls.dart';
import '../design/tms_icons.dart';

/// A labelled dropdown in the same filled, rounded box as `TmsTextField`.
/// Leave [value] null to show [hint] until something is picked.
class TmsDropdownField<T> extends StatelessWidget {
  const TmsDropdownField({
    super.key,
    required this.label,
    required this.value,
    required this.options,
    required this.format,
    required this.onChanged,
    this.hint,
    this.labelStyle,
  });

  final String label;
  final T? value;
  final Iterable<T> options;
  final String Function(T) format;
  final ValueChanged<T>? onChanged;
  final String? hint;
  final TextStyle? labelStyle;

  @override
  Widget build(BuildContext context) => Semantics(
    label: label,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: DesignSpace.label,
      children: [
        ExcludeSemantics(
          child: Text(label, style: labelStyle ?? setupLabel(context)),
        ),
        DecoratedBox(
          decoration: BoxDecoration(
            color: context.panel,
            border: Border.all(color: context.outline),
            borderRadius: BorderRadius.circular(15),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<T>(
              value: value,
              isExpanded: true,
              borderRadius: BorderRadius.circular(15),
              dropdownColor: context.panel,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 3),
              hint: hint == null
                  ? null
                  : Text(hint!, style: TextStyle(color: context.muted)),
              icon: Icon(TmsIcons.chevronDown, color: context.muted, size: 16),
              style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                color: context.foreground,
                fontSize: 16,
                letterSpacing: 0,
              ),
              items: [
                for (final option in options)
                  DropdownMenuItem(value: option, child: Text(format(option))),
              ],
              onChanged: onChanged == null
                  ? null
                  : (picked) {
                      if (picked != null) onChanged!(picked);
                    },
            ),
          ),
        ),
      ],
    ),
  );
}
