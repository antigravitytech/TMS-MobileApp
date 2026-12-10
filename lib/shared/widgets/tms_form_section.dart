import 'package:material_ui/material_ui.dart';

import '../design/design_tokens.dart';
import '../design/setup_controls.dart';

/// A labelled group in a form: the label, the control a fixed
/// [DesignSpace.label] below it, and optional helper text under the
/// control. Stack sections [DesignSpace.section] apart so each label
/// clearly belongs to its own control.
class TmsFormSection extends StatelessWidget {
  const TmsFormSection({
    super.key,
    required this.label,
    required this.child,
    this.helper,
  });
  final String label;
  final Widget child;
  final String? helper;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: DesignSpace.label,
    children: [
      Semantics(header: true, child: Text(label, style: setupLabel(context))),
      child,
      if (helper case final text?)
        Text(
          text,
          style: TextStyle(color: context.muted, fontSize: 12.5, height: 1.4),
        ),
    ],
  );
}
