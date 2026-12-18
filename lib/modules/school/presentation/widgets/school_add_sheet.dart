import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/config/environment.dart';
import '../../../../shared/design/design_tokens.dart';
import '../../../../shared/design/design_widgets.dart';
import '../../../../shared/design/tms_icons.dart';
import '../../../../shared/widgets/tms_button.dart';
import '../../../../shared/widgets/tms_chip.dart';
import '../../../../shared/widgets/tms_form_section.dart';
import '../../../../shared/widgets/tms_picker_box.dart';
import '../../../../shared/widgets/tms_text_field.dart';
import '../../../authentication/application/account_session.dart';
import '../../application/school_controller.dart';
import '../../domain/school_draft.dart';
import 'school_widgets.dart';
import '../../../../shared/widgets/tms_avatar.dart';

part 'school_add_parts.dart';

/// "Add to school": the web form's kinds, title ideas, child, subject, due
/// date, time and place, fee amount, checker and note.
Future<void> showSchoolAdd(BuildContext c, SchoolController controller) =>
    designSheet<void>(
      c,
      title: c.tr('school.add'),
      builder: (_) => _SchoolAddForm(controller: controller),
    );

class _SchoolAddForm extends ConsumerStatefulWidget {
  const _SchoolAddForm({required this.controller});
  final SchoolController controller;
  @override
  ConsumerState<_SchoolAddForm> createState() => _SchoolAddFormState();
}

class _SchoolAddFormState extends ConsumerState<_SchoolAddForm> {
  final _title = TextEditingController();
  final _place = TextEditingController();
  final _amount = TextEditingController();
  final _note = TextEditingController();
  late final DateTime _today = _day(DateTime.now());
  String _type = 'hw', _subject = '';
  late SchoolChild? _child = _defaultChild();
  late DateTime _due = _today.add(const Duration(days: 1));
  TimeOfDay? _time;
  late SchoolChild? _checker = _defaultChecker();
  SchoolAddOutcome? _error;
  bool _saving = false;

  SchoolController get _school => widget.controller;
  static DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);

  /// The child picked in the filter, else the first child, like the web.
  SchoolChild? _defaultChild() =>
      _school.selectedChild ?? _school.children.firstOrNull;

  /// Me, so I check it unless I choose someone else. The preview has no
  /// account IDs, so it uses the head of the house.
  SchoolChild? _defaultChecker() {
    final me = ref.read(accountSessionProvider)?.id;
    final members = _school.members;
    return members.where((m) => me != null && m.id == me).firstOrNull ??
        (ref.read(environmentProvider).isLive
            ? null
            : members.where((m) => m.name == _school.head).firstOrNull);
  }

  @override
  void dispose() {
    _title.dispose();
    _place.dispose();
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  void _setType(String type) => setState(() {
    _type = type;
    if (!schoolSubjectKinds.contains(type)) _subject = '';
  });

  Future<void> _pickDue() async {
    final chosen = await showDatePicker(
      context: context,
      initialDate: _due.isBefore(_today) ? _today : _due,
      firstDate: _today.subtract(const Duration(days: 365)),
      lastDate: DateTime(_today.year + 2),
      switchToInputEntryModeIcon: const Icon(TmsIcons.keyboard),
      switchToCalendarEntryModeIcon: const Icon(TmsIcons.calendar),
    );
    if (chosen != null && mounted) setState(() => _due = _day(chosen));
  }

  Future<void> _pickTime() async {
    final chosen = await showTimePicker(
      context: context,
      initialTime: _time ?? const TimeOfDay(hour: 9, minute: 0),
    );
    if (chosen != null && mounted) setState(() => _time = chosen);
  }

  Future<void> _save() async {
    if (_saving) return;
    final amountText = _amount.text.replaceAll(RegExp(r'[,\s₦]'), '');
    final amount = amountText.isEmpty ? null : num.tryParse(amountText);
    if (_type == 'fees' && amountText.isNotEmpty && amount == null) {
      return setState(() => _error = SchoolAddOutcome.invalidAmount);
    }
    final time = _time;
    final draft = SchoolDraft(
      type: _type,
      title: _title.text,
      child: _child,
      subject: _subject,
      due: _due,
      time: time == null
          ? null
          : '${time.hour.toString().padLeft(2, '0')}:'
                '${time.minute.toString().padLeft(2, '0')}',
      place: _place.text,
      amount: amount,
      checker: _checker,
      note: _note.text,
    );
    final saved = context.tr('school.saved');
    setState(() => _saving = true);
    final outcome = await _school.add(draft);
    if (!mounted) return;
    setState(() => _saving = false);
    switch (outcome) {
      case SchoolAddOutcome.added:
        designToast(context, saved);
        Navigator.pop(context);
      case SchoolAddOutcome.failed:
        designToast(context, context.tr('workspaces.try_again'));
      case SchoolAddOutcome.needTitle || SchoolAddOutcome.invalidAmount:
        setState(() => _error = outcome);
    }
  }

  @override
  Widget build(BuildContext c) {
    final meeting = schoolMeetingKinds.contains(_type);
    final time = _time;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: DesignSpace.section,
      children: [
        _KindGrid(selected: _type, onSelect: _setType),
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: DesignSpace.label,
          children: [
            TmsTextField(
              label: c.tr('school.field_title'),
              hint: c.tr('school.ph_$_type'),
              controller: _title,
              markRequired: true,
              textInputAction: TextInputAction.next,
              errorText: _error == SchoolAddOutcome.needTitle
                  ? c.tr('school.need_title')
                  : null,
              onChanged: (_) {
                if (_error == SchoolAddOutcome.needTitle) {
                  setState(() => _error = null);
                }
              },
            ),
            _Choices(
              options: [
                for (var i = 0; i < schoolIdeaCounts[_type]!; i++)
                  c.tr('school.ideas.$_type.$i'),
              ],
              selected: _title.text,
              onTap: (idea) => setState(() {
                _title.text = idea;
                if (_error == SchoolAddOutcome.needTitle) _error = null;
              }),
            ),
          ],
        ),
        TmsFormSection(
          label: c.tr('school.field_for'),
          child: _People(
            people: _school.children,
            selected: _child,
            noneLabel: c.tr('school.whole_family'),
            onSelect: (p) => setState(() => _child = p),
          ),
        ),
        if (schoolSubjectKinds.contains(_type))
          TmsFormSection(
            label: c.tr('school.field_subject'),
            child: _Choices(
              options: [
                for (var i = 0; i < schoolSubjectCount; i++)
                  c.tr('school.subjects.$i'),
              ],
              selected: _subject,
              onTap: (s) => setState(() => _subject = _subject == s ? '' : s),
            ),
          ),
        TmsFormSection(
          label: c.tr(meeting ? 'school.field_date' : 'school.field_due'),
          child: _DueChips(
            due: _due,
            today: _today,
            onPick: _pickDue,
            onSelect: (d) => setState(() => _due = d),
          ),
        ),
        if (meeting) ...[
          TmsFormSection(
            label: c.tr('school.field_time'),
            child: TmsPickerBox(
              icon: TmsIcons.clock,
              text: time == null
                  ? c.tr('school.time_hint')
                  : MaterialLocalizations.of(c).formatTimeOfDay(time),
              onTap: _pickTime,
            ),
          ),
          TmsTextField(
            label: c.tr('school.field_place'),
            hint: c.tr('school.place_hint'),
            controller: _place,
            textInputAction: TextInputAction.next,
          ),
        ],
        if (_type == 'fees')
          TmsTextField(
            label: c.tr('school.field_amount'),
            controller: _amount,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            errorText: _error == SchoolAddOutcome.invalidAmount
                ? c.tr('school.invalid_amount')
                : null,
            onChanged: (_) {
              if (_error == SchoolAddOutcome.invalidAmount) {
                setState(() => _error = null);
              }
            },
          ),
        TmsFormSection(
          label: c.tr('school.field_checker'),
          helper: c.tr('school.checker_hint'),
          child: _People(
            people: _school.members,
            selected: _checker,
            noneLabel: c.tr('school.no_checker'),
            onSelect: (p) => setState(() => _checker = p),
          ),
        ),
        TmsTextField(
          label: c.tr('school.field_note'),
          controller: _note,
          minLines: 2,
          maxLines: 4,
        ),
        TmsButton(label: c.tr('school.save'), busy: _saving, onPressed: _save),
      ],
    );
  }
}
