import 'package:material_ui/material_ui.dart';

import '../design/design_tokens.dart';
import '../design/setup_controls.dart';

/// A labelled group in a form: the label, the control a fixed
/// [DesignSpace.label] below it, and optional helper text under the
/// control. Stack sections [DesignSpace.section] apart so each label
/// clearly belongs to its own control. An [icon] sits before the label.
class TmsFormSection extends StatelessWidget {
  const TmsFormSection({
    super.key,
    required this.label,
    required this.child,
    this.helper,
    this.icon,
  });
  final String label;
  final Widget child;
  final String? helper;
  final IconData? icon;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: DesignSpace.label,
    children: [
      Semantics(
        header: true,
        child: Row(
          spacing: 6,
          children: [
            if (icon case final icon?)
              Icon(icon, size: 16, color: context.lavender),
            Flexible(child: Text(label, style: setupLabel(context))),
          ],
        ),
      ),
      child,
      if (helper case final text?)
        Text(
          text,
          style: TextStyle(color: context.muted, fontSize: 12.5, height: 1.4),
        ),
    ],
  );
}
