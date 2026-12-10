import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../shared/design/design_tokens.dart';
import '../../../../shared/design/design_widgets.dart';
import '../../../../shared/design/tms_icons.dart';
import '../../../../shared/widgets/tms_button.dart';
import '../../../../shared/widgets/tms_chip.dart';
import '../../../../shared/widgets/tms_form_section.dart';
import '../../../../shared/widgets/tms_picker_box.dart';
import '../../../../shared/widgets/tms_text_field.dart';
import '../../../workspace/domain/local_workspace.dart';
import '../../application/time_controller.dart';
import 'time_widgets.dart' show timeHours;

/// Logs time by hand and reports the outcome.
Future<void> showLogTimeSheet(
  BuildContext context,
  TimeActions actions,
  List<String> clients,
) async {
  final draft = await designSheet<TimeDraft>(
    context,
    title: context.tr('workspaces.sections.time.add'),
    builder: (_) => _LogTimeForm(clients: clients),
  );
  if (draft == null || !context.mounted) return;
  final outcome = await actions.log(draft);
  if (!context.mounted) return;
  designToast(context, switch (outcome) {
    TimeOutcome.saved => context.tr(
      'individual.logged',
      namedArgs: {
        'hours': timeHours(context, draft.minutes),
        'client': draft.client ?? adminClient,
      },
    ),
    TimeOutcome.invalid => context.tr('individual.time_entry.invalid'),
    _ => context.tr('workspaces.try_again'),
  });
}

/// An entry's details, with delete after a confirmation.
Future<void> showTimeEntrySheet(
  BuildContext context,
  TimeActions actions,
  WorkspaceRecord entry,
  String meta,
) async {
  final delete = await designSheet<bool>(
    context,
    title: entry.title,
    builder: (sheet) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        DesignLabel('$meta · ${timeHours(sheet, entry.duration)}'),
        DesignButton(
          sheet.tr('individual.time_entry.delete'),
          icon: TmsIcons.delete,
          color: DesignColor.rose,
          onPressed: () => Navigator.pop(sheet, true),
        ),
        DesignButton(
          sheet.tr('workspaces.cancel'),
          secondary: true,
          onPressed: () => Navigator.pop(sheet),
        ),
      ],
    ),
  );
  if (delete != true || !context.mounted) return;
  final outcome = await actions.remove(entry);
  if (!context.mounted) return;
  designToast(
    context,
    context.tr(
      outcome == TimeOutcome.saved
          ? 'individual.time_entry.deleted'
          : 'workspaces.try_again',
    ),
  );
}

/// The web's Log time dialog: task, client, date, hours and Billable.
class _LogTimeForm extends StatefulWidget {
  const _LogTimeForm({required this.clients});

  /// Active clients, offered as quick picks for the client.
  final List<String> clients;
  @override
  State<_LogTimeForm> createState() => _LogTimeFormState();
}

enum _LogTimeIssue { title, client, hours }

class _LogTimeFormState extends State<_LogTimeForm> {
  final _title = TextEditingController();
  final _client = TextEditingController();
  final _hours = TextEditingController(text: '1');
  bool _billable = true;
  DateTime _date = DateUtils.dateOnly(DateTime.now());
  _LogTimeIssue? _issue;

  bool get _admin =>
      _client.text.trim().toLowerCase() == adminClient.toLowerCase();

  @override
  void dispose() {
    _title.dispose();
    _client.dispose();
    _hours.dispose();
    super.dispose();
  }

  /// Hours as typed, with a comma or a point; null unless it's a number.
  double? get _typedHours =>
      double.tryParse(_hours.text.trim().replaceAll(',', '.'));

  void _save() {
    final hours = _typedHours;
    final issue = _title.text.trim().isEmpty
        ? _LogTimeIssue.title
        : _client.text.trim().isEmpty
        ? _LogTimeIssue.client
        : hours == null || hours <= 0 || hours > 24
        ? _LogTimeIssue.hours
        : null;
    if (issue != null) return setState(() => _issue = issue);
    Navigator.pop<TimeDraft>(context, (
      title: _title.text.trim(),
      client: _admin ? null : _client.text.trim(),
      minutes: (hours! * 60).round(),
      date: _date,
      billable: !_admin && _billable,
    ));
  }

  Future<void> _pickDate() async {
    final today = DateUtils.dateOnly(DateTime.now());
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(today.year - 1),
      lastDate: today,
      switchToInputEntryModeIcon: const Icon(TmsIcons.keyboard),
      switchToCalendarEntryModeIcon: const Icon(TmsIcons.calendar),
    );
    if (picked != null && mounted) setState(() => _date = picked);
  }

  @override
  Widget build(BuildContext context) {
    final day = DateFormat.yMMMd(context.locale.toLanguageTag());
    final picks = [...widget.clients, adminClient];
    String? error(_LogTimeIssue issue, String key) =>
        _issue == issue ? context.tr(key) : null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: DesignSpace.field,
      children: [
        TmsTextField(
          label: context.tr('individual.time_entry.task'),
          hint: context.tr('individual.time_entry.what'),
          controller: _title,
          autofocus: true,
          textInputAction: TextInputAction.next,
          errorText: error(
            _LogTimeIssue.title,
            'individual.time_entry.need_title',
          ),
          onChanged: (_) {
            if (_issue == _LogTimeIssue.title) setState(() => _issue = null);
          },
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: DesignSpace.label,
          children: [
            TmsTextField(
              label: context.tr('individual.time_entry.client'),
              controller: _client,
              textInputAction: TextInputAction.next,
              errorText: error(
                _LogTimeIssue.client,
                'individual.time_entry.need_client',
              ),
              onChanged: (_) => setState(() {
                if (_issue == _LogTimeIssue.client) _issue = null;
              }),
            ),
            TmsChipRow(
              padding: 0,
              children: [
                for (final name in picks)
                  TmsChip(
                    label: name,
                    compact: true,
                    selected: _client.text.trim() == name,
                    onTap: () => setState(() {
                      _client.text = name;
                      if (_issue == _LogTimeIssue.client) _issue = null;
                    }),
                  ),
              ],
            ),
          ],
        ),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: DesignSpace.item,
          children: [
            Expanded(
              child: TmsFormSection(
                label: context.tr('individual.time_entry.date'),
                child: TmsPickerBox(
                  icon: TmsIcons.calendar,
                  text: day.format(_date),
                  onTap: _pickDate,
                ),
              ),
            ),
            Expanded(
              child: TmsTextField(
                label: context.tr('individual.time_entry.hours'),
                controller: _hours,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                errorText: error(
                  _LogTimeIssue.hours,
                  'individual.time_entry.bad_hours',
                ),
                onChanged: (_) {
                  if (_issue == _LogTimeIssue.hours) {
                    setState(() => _issue = null);
                  }
                },
              ),
            ),
          ],
        ),
        CheckboxListTile(
          contentPadding: EdgeInsets.zero,
          controlAffinity: ListTileControlAffinity.leading,
          dense: true,
          title: Text(
            context.tr('individual.billable'),
            style: const TextStyle(fontSize: 15),
          ),
          subtitle: _admin
              ? Text(context.tr('individual.time_entry.admin_not_billable'))
              : null,
          value: !_admin && _billable,
          onChanged: _admin
              ? null
              : (v) => setState(() => _billable = v ?? false),
        ),
        Row(
          spacing: 10,
          children: [
            Expanded(
              child: TmsButton(
                label: context.tr('workspaces.cancel'),
                outlined: true,
                onPressed: () => Navigator.pop(context),
              ),
            ),
            Expanded(
              flex: 2,
              child: TmsButton(
                label: context.tr('workspaces.save'),
                onPressed: _save,
              ),
            ),
          ],
        ),
      ],
    );
  }
}
