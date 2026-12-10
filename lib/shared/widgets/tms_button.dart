import 'package:material_ui/material_ui.dart';

import '../design/design_tokens.dart';

/// The app's full-width primary action, as on the sign-in page: a tall
/// purple button with rounded corners.
///
/// While [busy] it stays lit, ignores taps and shows a spinner, beside
/// [busyLabel] when one is given. A null [onPressed] greys it out. Pass
/// [outlined] for the lavender-outlined secondary version.
class TmsButton extends StatelessWidget {
  const TmsButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.busy = false,
    this.busyLabel,
    this.trailingIcon,
    this.textStyle,
    this.outlined = false,
  });

  final String label;
  final String? busyLabel;
  final VoidCallback? onPressed;
  final bool busy;

  /// An icon after the label, such as an arrow for "open".
  final IconData? trailingIcon;

  /// Overrides the label style when a screen's design needs it.
  final TextStyle? textStyle;
  final bool outlined;

  @override
  Widget build(BuildContext context) {
    final ink = outlined ? context.lavender : DesignColor.ink;
    final spinner = SizedBox.square(
      dimension: 18,
      child: CircularProgressIndicator(
        strokeWidth: 2.5,
        color: ink,
        backgroundColor: ink.withValues(alpha: .25),
      ),
    );
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(15),
    );
    final style =
        textStyle ??
        Theme.of(context).textTheme.labelLarge?.copyWith(
          fontSize: 15.5,
          fontWeight: FontWeight.w700,
        );
    const size = Size(double.infinity, 52);
    final action = busy ? () {} : onPressed;
    final content = AnimatedSwitcher(
      duration: const Duration(milliseconds: 180),
      child: Row(
        key: ValueKey(busy),
        mainAxisAlignment: MainAxisAlignment.center,
        spacing: 8,
        children: [
          if (busy) spinner,
          if (!busy || busyLabel != null)
            Flexible(
              child: Text(
                busy ? busyLabel! : label,
                textAlign: TextAlign.center,
              ),
            ),
          if (!busy && trailingIcon != null) Icon(trailingIcon, size: 18),
        ],
      ),
    );
    if (outlined) {
      return OutlinedButton(
        style: OutlinedButton.styleFrom(
          minimumSize: size,
          foregroundColor: context.lavender,
          side: BorderSide(color: DesignColor.purple.withValues(alpha: .8)),
          shape: shape,
          textStyle: style,
        ),
        onPressed: action,
        child: content,
      );
    }
    return FilledButton(
      style: FilledButton.styleFrom(
        minimumSize: size,
        backgroundColor: DesignColor.purple,
        foregroundColor: DesignColor.ink,
        shape: shape,
        textStyle: style,
      ),
      onPressed: action,
      child: content,
    );
  }
}
