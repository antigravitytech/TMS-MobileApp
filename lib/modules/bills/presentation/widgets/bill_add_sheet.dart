import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/design/design_tokens.dart';
import '../../../../shared/design/design_widgets.dart';
import '../../../../shared/design/setup_controls.dart';
import '../../../../shared/design/tms_icons.dart';
import '../../../../shared/widgets/tms_button.dart';
import '../../../../shared/widgets/tms_picker_box.dart';
import '../../../../shared/widgets/tms_text_field.dart';
import '../../../workspace/presentation/widgets/workspace_ui.dart';
import '../../application/bills_controller.dart';

/// "Add bill" sheet, matching the web form: bill, amount, already paid, due
/// date and note.
Future<void> showBillAdd(BuildContext context, String workspaceId) =>
    designSheet<void>(
      context,
      title: context.tr('bills.add'),
      builder: (_) => _BillAddForm(workspaceId: workspaceId),
    );

class _BillAddForm extends ConsumerStatefulWidget {
  const _BillAddForm({required this.workspaceId});
  final String workspaceId;
  @override
  ConsumerState<_BillAddForm> createState() => _BillAddFormState();
}

class _BillAddFormState extends ConsumerState<_BillAddForm> {
  final _name = TextEditingController();
  final _amount = TextEditingController();
  final _paid = TextEditingController(text: '0');
  final _note = TextEditingController();
  DateTime? _due;
  BillAddOutcome? _error;
  bool _saving = false;

  @override
  void dispose() {
    _name.dispose();
    _amount.dispose();
    _paid.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    final done = context.tr('bills.added');
    final failed = context.tr('workspaces.try_again');
    setState(() => _saving = true);
    final outcome = await ref
        .read(billsControllerProvider(widget.workspaceId).notifier)
        .add(
          name: _name.text,
          amount: _amount.text,
          paid: _paid.text,
          due: _due,
          note: _note.text,
        );
    if (!mounted) return;
    setState(() => _saving = false);
    switch (outcome) {
      case BillAddOutcome.added:
        navigator.pop();
        messenger
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(content: Text(done), behavior: SnackBarBehavior.floating),
          );
      case BillAddOutcome.failed:
        designToast(context, failed);
      default:
        setState(() => _error = outcome);
    }
  }

  String? _errorFor(BillAddOutcome field, String key) =>
      _error == field ? context.tr(key) : null;

  void _clear(BillAddOutcome field) {
    if (_error == field) setState(() => _error = null);
  }

  @override
  Widget build(BuildContext c) {
    final due = _due;
    const money = TextInputType.numberWithOptions(decimal: true);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: DesignSpace.field,
      children: [
        TmsTextField(
          label: c.tr('bills.field_name'),
          hint: c.tr('bills.name_hint'),
          controller: _name,
          autofocus: true,
          markRequired: true,
          textInputAction: TextInputAction.next,
          errorText: _errorFor(BillAddOutcome.needName, 'bills.need_name'),
          onChanged: (_) => _clear(BillAddOutcome.needName),
        ),
        TmsTextField(
          label: c.tr('bills.field_amount'),
          controller: _amount,
          keyboardType: money,
          markRequired: true,
          textInputAction: TextInputAction.next,
          errorText: _errorFor(BillAddOutcome.needAmount, 'bills.need_amount'),
          onChanged: (_) => _clear(BillAddOutcome.needAmount),
        ),
        TmsTextField(
          label: c.tr('bills.field_paid'),
          controller: _paid,
          keyboardType: money,
          textInputAction: TextInputAction.next,
          errorText: _errorFor(
            BillAddOutcome.invalidPaid,
            'bills.invalid_paid',
          ),
          onChanged: (_) => _clear(BillAddOutcome.invalidPaid),
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 5,
          children: [
            Text(c.tr('bills.field_due'), style: setupLabel(c)),
            TmsPickerBox(
              icon: TmsIcons.calendar,
              text: due == null
                  ? c.tr('bills.pick_due')
                  : DateFormat.yMMMEd(c.locale.toString()).format(due),
              onTap: () async {
                final picked = await pickWorkspaceDate(c, _due);
                if (picked != null && mounted) setState(() => _due = picked);
              },
            ),
          ],
        ),
        TmsTextField(
          label: c.tr('bills.field_note'),
          controller: _note,
          minLines: 2,
          maxLines: 4,
        ),
        TmsButton(
          label: c.tr('workspaces.save'),
          busy: _saving,
          onPressed: _save,
        ),
      ],
    );
  }
}
