import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../shared/design/design_tokens.dart';
import '../../../../shared/design/tms_icons.dart';
import '../../application/collaborators_controller.dart';

/// The web's email box: typed or pasted addresses turn into chips on a
/// space, comma, Enter or leaving the field, and each chip has its own
/// remove button. [onChanged] gets the chips and what is still
/// typed, so a last address counts without pressing Enter.
class InviteEmailField extends StatefulWidget {
  const InviteEmailField({
    super.key,
    required this.label,
    required this.onChanged,
  });
  final String label;
  final void Function(List<String> emails, String typed) onChanged;

  @override
  State<InviteEmailField> createState() => _InviteEmailFieldState();
}

class _InviteEmailFieldState extends State<InviteEmailField> {
  final _text = TextEditingController();
  final _focus = FocusNode();
  var _emails = <String>[];

  @override
  void initState() {
    super.initState();
    _focus.addListener(() {
      if (!_focus.hasFocus) _take(_text.text);
      setState(() {});
    });
  }

  @override
  void dispose() {
    _text.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _take(String raw) {
    final split = splitInviteEmails(raw);
    setState(() => _emails = {..._emails, ...split.emails}.toList());
    if (_text.text != split.rest) _text.text = split.rest;
    _notify();
  }

  void _notify() => widget.onChanged(_emails, _text.text);

  void _remove(String email) {
    setState(() => _emails = [..._emails]..remove(email));
    _notify();
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: DesignSpace.label,
    children: [
      Text(
        widget.label,
        style: TextStyle(fontSize: 13, color: context.lavender),
      ),
      GestureDetector(
        onTap: _focus.requestFocus,
        child: Container(
          constraints: const BoxConstraints(minHeight: 54),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
            color: context.panel,
            borderRadius: BorderRadius.circular(15),
            border: Border.all(
              color: _focus.hasFocus ? DesignColor.purple : context.outline,
              width: _focus.hasFocus ? 1.5 : 1,
            ),
          ),
          child: Wrap(
            spacing: 6,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              for (final email in _emails)
                Container(
                  height: 30,
                  padding: const EdgeInsets.only(left: 10, right: 2),
                  decoration: BoxDecoration(
                    color: DesignColor.purple.withValues(alpha: .14),
                    borderRadius: BorderRadius.circular(30),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(email, style: const TextStyle(fontSize: 12.5)),
                      IconButton(
                        tooltip: context.tr(
                          'individual.collaborators.remove_email',
                          namedArgs: {'email': email},
                        ),
                        visualDensity: VisualDensity.compact,
                        iconSize: 14,
                        onPressed: () => _remove(email),
                        icon: const Icon(TmsIcons.close),
                      ),
                    ],
                  ),
                ),
              ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 160),
                child: IntrinsicWidth(
                  child: TextField(
                    controller: _text,
                    focusNode: _focus,
                    keyboardType: TextInputType.emailAddress,
                    textInputAction: TextInputAction.done,
                    autocorrect: false,
                    style: const TextStyle(fontSize: 14),
                    decoration: InputDecoration(
                      hintText: _emails.isEmpty
                          ? context.tr('individual.collaborators.emails_hint')
                          : null,
                      border: InputBorder.none,
                      isDense: true,
                      filled: false,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 4,
                        vertical: 8,
                      ),
                    ),
                    onChanged: (value) => RegExp(r'[\s,;]$').hasMatch(value)
                        ? _take(value)
                        : _notify(),
                    onSubmitted: (value) {
                      _take(value);
                      _focus.requestFocus();
                    },
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ],
  );
}
