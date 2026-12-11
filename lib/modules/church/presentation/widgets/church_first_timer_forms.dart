import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/services/browser_service.dart';
import '../../../../shared/design/design_tokens.dart';
import '../../../../shared/design/design_widgets.dart';
import '../../../../shared/design/tms_icons.dart';
import '../../../../shared/kit/kit.dart';
import '../../../../shared/kit/kit_visuals.dart';
import '../../../../shared/widgets/tms_button.dart';
import '../../../../shared/widgets/tms_chip.dart';
import '../../../../shared/widgets/tms_form_section.dart';
import '../../../../shared/widgets/tms_member_picker.dart';
import '../../../../shared/widgets/tms_text_field.dart';
import '../../../authentication/application/account_session.dart';
import '../../../workspace/domain/local_workspace.dart';
import '../../application/church_controller.dart';
import '../../domain/church_care.dart';
import 'church_feedback.dart';

part 'church_first_timer_details.dart';

/// Adds a first-timer from the welcome card: name, phone, email, who they
/// came with, the day they first came and a unit they're interested in.
Future<void> showFirstTimerSheet(
  BuildContext context,
  ChurchController actions, {
  List<String> units = const [],
}) => designSheet<void>(
  context,
  title: context.tr('church.add_first_timer_title'),
  builder: (_) => _FirstTimerForm(actions: actions, units: units),
);

class _FirstTimerForm extends StatefulWidget {
  const _FirstTimerForm({required this.actions, required this.units});
  final ChurchController actions;
  final List<String> units;
  @override
  State<_FirstTimerForm> createState() => _FirstTimerFormState();
}

class _FirstTimerFormState extends State<_FirstTimerForm> {
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _email = TextEditingController();
  final _cameWith = TextEditingController();
  DateTime _firstVisit = DateUtils.dateOnly(DateTime.now());
  String _interest = '';
  bool _saving = false, _missingName = false;

  @override
  void dispose() {
    for (final c in [_name, _phone, _email, _cameWith]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    final name = _name.text.trim();
    setState(() => _missingName = name.isEmpty);
    if (name.isEmpty) return;
    setState(() => _saving = true);
    final ok = await widget.actions.addFirstTimer((
      name: name,
      phone: _phone.text,
      email: _email.text,
      cameWith: _cameWith.text,
      firstVisit: _firstVisit,
      interest: _interest,
    ));
    if (!mounted) return;
    setState(() => _saving = false);
    designToast(
      context,
      ok
          ? context.tr('church.first_added', namedArgs: {'name': name})
          : context.tr('workspaces.try_again'),
    );
    if (ok) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext c) => Column(
    spacing: DesignSpace.field,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      TmsTextField(
        label: c.tr('church.live.name'),
        hint: c.tr('church.first_name_hint'),
        controller: _name,
        autofocus: true,
        markRequired: true,
        enabled: !_saving,
        errorText: _missingName ? c.tr('church.live.name_required') : null,
      ),
      TmsTextField(
        label: c.tr('workspaces.fields.phone'),
        hint: '+234…',
        controller: _phone,
        keyboardType: TextInputType.phone,
        enabled: !_saving,
      ),
      TmsTextField(
        label: c.tr('workspaces.fields.email'),
        controller: _email,
        keyboardType: TextInputType.emailAddress,
        enabled: !_saving,
      ),
      TmsTextField(
        label: c.tr('church.live.came_with'),
        hint: c.tr('church.live.came_with_hint'),
        controller: _cameWith,
        enabled: !_saving,
      ),
      TmsFormSection(
        label: c.tr('church.live.first_visit'),
        child: ChurchDateBox(
          date: _firstVisit,
          enabled: !_saving,
          onChanged: (day) => setState(() => _firstVisit = day),
        ),
      ),
      if (widget.units.isNotEmpty)
        TmsFormSection(
          label: c.tr('church.live.interest'),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              TmsChip(
                label: c.tr('church.live.no_interest'),
                selected: _interest.isEmpty,
                onTap: () => setState(() => _interest = ''),
              ),
              for (final unit in widget.units)
                TmsChip(
                  label: unit,
                  selected: unit == _interest,
                  onTap: () => setState(() => _interest = unit),
                ),
            ],
          ),
        ),
      DesignLabel(c.tr('church.first_note')),
      TmsButton(
        label: c.tr('church.add'),
        busy: _saving,
        onPressed: _saving ? null : _save,
      ),
    ],
  );
}
