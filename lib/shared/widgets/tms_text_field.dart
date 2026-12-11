import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';

import '../design/design_tokens.dart';
import '../design/setup_controls.dart';
import '../design/tms_icons.dart';

/// The app's standard text field, as on the sign-in page: a label above a
/// filled, rounded box that turns purple on focus.
///
/// Pass [password] for a hidden value with a show/hide eye. Give either a
/// [controller] or an [initialValue] with [onChanged].
class TmsTextField extends StatefulWidget {
  const TmsTextField({
    super.key,
    required this.label,
    this.hint,
    this.controller,
    this.initialValue,
    this.onChanged,
    this.onSubmitted,
    this.keyboardType,
    this.textInputAction,
    this.autofillHints,
    this.suffix,
    this.errorText,
    this.labelStyle,
    this.password = false,
    this.enabled = true,
    this.autofocus = false,
    this.minLines,
    this.maxLines = 1,
    this.markRequired = false,
    this.hideLabel = false,
    this.fillColor,
    this.focusNode,
    this.maxLength,
    this.textCapitalization = TextCapitalization.none,
  });

  /// Adds a red asterisk after the label.
  final bool markRequired;

  /// Keeps [label] for screen readers only, for designs with no visible label.
  final bool hideLabel;

  /// The box's fill; the panel colour by default. Pass the page background
  /// for a field on a panel-coloured sheet so the box stands out.
  final Color? fillColor;

  /// Lets a screen move focus here, such as after an "Add" action.
  final FocusNode? focusNode;

  final String label;
  final String? hint, initialValue, errorText;
  final TextEditingController? controller;
  final ValueChanged<String>? onChanged, onSubmitted;
  final TextInputType? keyboardType;

  /// Defaults to done when [onSubmitted] is set, otherwise next.
  final TextInputAction? textInputAction;
  final Iterable<String>? autofillHints;

  /// A trailing action; ignored for [password] fields, which show the eye.
  final Widget? suffix;
  final TextStyle? labelStyle;
  final bool password, enabled, autofocus;

  /// Lines for a longer answer, such as a description; one by default.
  final int? minLines, maxLines;

  /// A character limit, shown as a counter under the box.
  final int? maxLength;
  final TextCapitalization textCapitalization;

  @override
  State<TmsTextField> createState() => _TmsTextFieldState();
}

class _TmsTextFieldState extends State<TmsTextField> {
  late bool _hidden = widget.password;

  @override
  Widget build(BuildContext context) {
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(15),
      borderSide: BorderSide(color: context.outline),
    );
    final error = border.copyWith(
      borderSide: BorderSide(color: Theme.of(context).colorScheme.error),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 5,
      children: [
        if (!widget.hideLabel)
          ExcludeSemantics(
            child: Text.rich(
              TextSpan(
                text: widget.label,
                children: [
                  if (widget.markRequired)
                    TextSpan(
                      text: ' *',
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                ],
              ),
              style: widget.labelStyle ?? setupLabel(context),
            ),
          ),
        Semantics(
          label: widget.label,
          child: TextFormField(
            controller: widget.controller,
            initialValue: widget.controller == null
                ? widget.initialValue
                : null,
            onChanged: widget.onChanged,
            onFieldSubmitted: widget.onSubmitted,
            enabled: widget.enabled,
            autofocus: widget.autofocus,
            focusNode: widget.focusNode,
            obscureText: _hidden,
            minLines: widget.password ? null : widget.minLines,
            maxLines: widget.password ? 1 : widget.maxLines,
            autocorrect: !widget.password,
            enableSuggestions: !widget.password,
            keyboardType: widget.keyboardType,
            maxLength: widget.maxLength,
            textCapitalization: widget.textCapitalization,
            autofillHints: widget.autofillHints,
            textInputAction:
                widget.textInputAction ??
                (widget.maxLines != 1
                    ? TextInputAction.newline
                    : widget.onSubmitted == null
                    ? TextInputAction.next
                    : TextInputAction.done),
            style: TextStyle(
              fontSize: 16,
              letterSpacing: 0,
              color: context.foreground,
            ),
            decoration: InputDecoration(
              hintText: widget.hint,
              hintStyle: TextStyle(color: context.muted),
              errorText: widget.errorText,
              isDense: true,
              filled: true,
              fillColor: widget.fillColor ?? context.panel,
              constraints: const BoxConstraints(minHeight: 54),
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 16,
              ),
              enabledBorder: border,
              disabledBorder: border,
              focusedBorder: border.copyWith(
                borderSide: const BorderSide(color: DesignColor.purple),
              ),
              errorBorder: error,
              focusedErrorBorder: error,
              suffixIcon: widget.password
                  ? IconButton(
                      tooltip: context.tr(
                        _hidden
                            ? 'onboarding.show_password'
                            : 'onboarding.hide_password',
                      ),
                      icon: Icon(
                        _hidden ? TmsIcons.visibility : TmsIcons.visibilityOff,
                        size: 20,
                        color: context.muted,
                      ),
                      onPressed: () => setState(() => _hidden = !_hidden),
                    )
                  : widget.suffix,
            ),
          ),
        ),
      ],
    );
  }
}
