import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../shared/design/design_widgets.dart';
import '../../../../shared/design/tms_icons.dart';

/// A source editor keeps existing HTML intact and adds common formatting
/// around the user's selection.
class ProposalHtmlEditor extends StatefulWidget {
  const ProposalHtmlEditor({
    super.key,
    required this.html,
    required this.enabled,
    required this.onChanged,
  });

  final String html;
  final bool enabled;
  final ValueChanged<String> onChanged;

  @override
  State<ProposalHtmlEditor> createState() => _ProposalHtmlEditorState();
}

class _ProposalHtmlEditorState extends State<ProposalHtmlEditor> {
  late final text = TextEditingController(text: widget.html);
  final focus = FocusNode();
  final history = UndoHistoryController();

  @override
  void didUpdateWidget(ProposalHtmlEditor oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.html != widget.html && text.text != widget.html) {
      text.text = widget.html;
    }
  }

  @override
  void dispose() {
    text.dispose();
    focus.dispose();
    history.dispose();
    super.dispose();
  }

  void insert(String before, String after) {
    final value = text.value;
    final selection = value.selection.isValid
        ? value.selection
        : TextSelection.collapsed(offset: value.text.length);
    final body = value.text.substring(selection.start, selection.end);
    final start = selection.start + before.length;
    final html = value.text.replaceRange(
      selection.start,
      selection.end,
      '$before$body$after',
    );
    text.value = TextEditingValue(
      text: html,
      selection: TextSelection(
        baseOffset: start,
        extentOffset: start + body.length,
      ),
    );
    widget.onChanged(html);
    focus.requestFocus();
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 8,
    children: [
      DesignLabel(context.tr('individual.proposal.format_help')),
      Wrap(
        children: [
          for (final (key, icon, before, after) in [
            ('workspaces.format.heading', TmsIcons.heading, '<h2>', '</h2>'),
            ('workspaces.format.bold', TmsIcons.bold, '<strong>', '</strong>'),
            ('workspaces.format.italic', TmsIcons.italic, '<em>', '</em>'),
            (
              'individual.proposal.underline',
              TmsIcons.underline,
              '<u>',
              '</u>',
            ),
            (
              'individual.proposal.strike',
              TmsIcons.strikethrough,
              '<s>',
              '</s>',
            ),
            (
              'workspaces.format.quote',
              TmsIcons.quote,
              '<blockquote>',
              '</blockquote>',
            ),
            ('workspaces.format.list', TmsIcons.list, '<ul><li>', '</li></ul>'),
            (
              'individual.proposal.numbered_list',
              TmsIcons.numberedList,
              '<ol><li>',
              '</li></ol>',
            ),
            (
              'individual.proposal.center',
              TmsIcons.alignCenter,
              '<p style="text-align: center">',
              '</p>',
            ),
          ])
            IconButton(
              tooltip: context.tr(key),
              icon: Icon(icon, size: 19),
              onPressed: widget.enabled ? () => insert(before, after) : null,
            ),
          ValueListenableBuilder(
            valueListenable: history,
            builder: (context, value, _) => IconButton(
              tooltip: context.tr('workspaces.format.undo'),
              icon: const Icon(TmsIcons.undo, size: 19),
              onPressed: widget.enabled && value.canUndo ? history.undo : null,
            ),
          ),
        ],
      ),
      TextField(
        controller: text,
        focusNode: focus,
        undoController: history,
        readOnly: !widget.enabled,
        minLines: 6,
        maxLines: 14,
        keyboardType: TextInputType.multiline,
        decoration: InputDecoration(
          labelText: context.tr('individual.proposal.html_body'),
          alignLabelWithHint: true,
        ),
        onChanged: widget.onChanged,
      ),
    ],
  );
}
