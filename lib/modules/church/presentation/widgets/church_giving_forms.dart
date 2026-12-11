import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/design/design_tokens.dart';
import '../../../../shared/design/design_widgets.dart';
import '../../../../shared/design/tms_icons.dart';
import '../../../../shared/widgets/tms_button.dart';
import '../../../../shared/widgets/tms_chip.dart';
import '../../../../shared/widgets/tms_form_section.dart';
import '../../../../shared/widgets/tms_member_picker.dart';
import '../../../../shared/widgets/tms_text_field.dart';
import '../../../workspace/domain/workspace_amount.dart';
import '../../../workspace/presentation/widgets/workspace_ui.dart'
    show workspaceAmount;
import '../../application/church_services.dart';
import '../../domain/church_giving.dart';
import 'church_feedback.dart';

part 'church_fund_forms.dart';

const _money = TextInputType.numberWithOptions(decimal: true);

/// Records a gift: fund, amount, how it was given, the day, who gave
/// (a member, a typed name, or neither for anonymous) and a note.
Future<void> showChurchGiftForm(
  BuildContext context, {
  required String workspaceId,
  required List<ChurchFund> funds,
  String? fundId,
}) => designSheet<void>(
  context,
  title: context.tr('church.record_giving'),
  builder: (_) =>
      _GiftForm(workspaceId: workspaceId, funds: funds, fundId: fundId),
);

/// Fund choice chips, wrapped so every fund stays visible.
class _FundChoice extends StatelessWidget {
  const _FundChoice({
    required this.funds,
    required this.selected,
    required this.onChanged,
  });
  final List<ChurchFund> funds;
  final String? selected;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) => TmsFormSection(
    label: context.tr('church.live.fund'),
    child: Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final f in funds)
          TmsChip(
            label: f.name,
            selected: f.id == selected,
            onTap: () => onChanged(f.id),
          ),
      ],
    ),
  );
}

class _GiftForm extends ConsumerStatefulWidget {
  const _GiftForm({
    required this.workspaceId,
    required this.funds,
    this.fundId,
  });
  final String workspaceId;
  final List<ChurchFund> funds;
  final String? fundId;
  @override
  ConsumerState<_GiftForm> createState() => _GiftFormState();
}

class _GiftFormState extends ConsumerState<_GiftForm> {
  final _amount = TextEditingController();
  final _name = TextEditingController();
  final _note = TextEditingController();
  late String? _fund =
      widget.fundId ??
      widget.funds.where((f) => f.kind == 'offering').firstOrNull?.id ??
      widget.funds.firstOrNull?.id;
  String _method = 'cash';
  DateTime _date = DateUtils.dateOnly(DateTime.now());
  String? _member;
  Object? _error;

  @override
  void dispose() {
    for (final c in [_amount, _name, _note]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    setState(() => _error = null);
    final fund = widget.funds.where((f) => f.id == _fund).firstOrNull;
    try {
      await ref
          .read(churchServicesProvider(widget.workspaceId).notifier)
          .recordGift(
            fundId: _fund ?? '',
            amount: _amount.text,
            method: _method,
            giver: _name.text,
            memberId: _member,
            date: _date,
            note: _note.text,
          );
      if (!mounted) return;
      designToast(
        context,
        context.tr(
          'church.gift_saved',
          namedArgs: {
            'amount': workspaceAmount(
              context,
              parseWorkspaceAmount(_amount.text) ?? 0,
            ),
            'fund': fund?.name ?? '',
          },
        ),
      );
      Navigator.pop(context);
    } on Exception catch (error) {
      if (mounted) setState(() => _error = error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final busy =
        ref.watch(churchServicesProvider(widget.workspaceId)).value?.saving ==
        true;
    return Column(
      spacing: DesignSpace.field,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ?switch (_error) {
          final error? => ChurchFormError(error),
          null => null,
        },
        _FundChoice(
          funds: widget.funds,
          selected: _fund,
          onChanged: (id) => setState(() => _fund = id),
        ),
        TmsTextField(
          label: context.tr('church.live.amount'),
          controller: _amount,
          keyboardType: _money,
          enabled: !busy,
          markRequired: true,
        ),
        TmsFormSection(
          label: context.tr('church.live.method'),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final m in churchGiftMethods)
                TmsChip(
                  label: context.tr('church.methods.$m'),
                  selected: m == _method,
                  onTap: () => setState(() => _method = m),
                ),
            ],
          ),
        ),
        TmsFormSection(
          label: context.tr('church.live.date'),
          child: ChurchDateBox(
            date: _date,
            enabled: !busy,
            onChanged: (day) => setState(() => _date = day),
          ),
        ),
        TmsFormSection(
          label: context.tr('church.live.giver'),
          child: TmsMemberPicker(
            title: context.tr('church.live.giver'),
            people: churchPickerMembers(ref, widget.workspaceId),
            multiple: false,
            enabled: !busy,
            placeholder: context.tr('church.live.pick_someone'),
            selected: {?_member},
            onChanged: (ids) => setState(() => _member = ids.firstOrNull),
          ),
        ),
        if (_member == null)
          TmsTextField(
            label: context.tr('church.live.or_name'),
            hint: context.tr('church.live.anonymous_hint'),
            controller: _name,
            enabled: !busy,
          ),
        TmsTextField(
          label: context.tr('church.live.note'),
          controller: _note,
          enabled: !busy,
        ),
        TmsButton(
          label: context.tr('church.record'),
          busy: busy,
          onPressed: busy ? null : _save,
        ),
      ],
    );
  }
}
