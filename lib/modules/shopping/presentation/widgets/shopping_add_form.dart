import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../shared/design/design_tokens.dart';
import '../../../../shared/design/design_widgets.dart';
import '../../../../shared/widgets/tms_button.dart';
import '../../../../shared/widgets/tms_text_field.dart';

/// What the Add item sheet asks for.
typedef ShoppingDraft = ({String title, String note});

/// Opens the Add item sheet. [onSave] runs the request and returns whether it
/// saved; the sheet closes only when it did.
Future<void> showShoppingAddSheet(
  BuildContext context, {
  required Future<bool> Function(ShoppingDraft draft) onSave,
}) => designSheet<void>(
  context,
  title: context.tr('shopping.add_item'),
  builder: (_) => _AddItemForm(onSave: onSave),
);

class _AddItemForm extends StatefulWidget {
  const _AddItemForm({required this.onSave});
  final Future<bool> Function(ShoppingDraft draft) onSave;

  @override
  State<_AddItemForm> createState() => _AddItemFormState();
}

class _AddItemFormState extends State<_AddItemForm> {
  late final _title = TextEditingController();
  final _note = TextEditingController();
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _title.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _title.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_title.text.trim().isEmpty || _saving) return;
    setState(() => _saving = true);
    final saved = await widget.onSave((title: _title.text, note: _note.text));
    if (!mounted) return;
    if (saved) return Navigator.pop(context);
    setState(() => _saving = false);
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: DesignSpace.field,
    children: [
      TmsTextField(
        label: context.tr('shopping.item'),
        controller: _title,
        autofocus: true,
        markRequired: true,
        textInputAction: TextInputAction.next,
      ),
      TmsTextField(
        label: context.tr('shopping.note'),
        hint: context.tr('shopping.note_hint'),
        controller: _note,
        minLines: 2,
        maxLines: 4,
      ),
      TmsButton(
        label: context.tr('workspaces.save'),
        busy: _saving,
        onPressed: _title.text.trim().isEmpty ? null : _save,
      ),
    ],
  );
}
