import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

import '../../../../shared/design/design_tokens.dart';
import '../../../../shared/design/design_widgets.dart';
import '../../../../shared/design/tms_icons.dart';
import '../../../workspace/domain/local_workspace.dart';
import '../../../workspace/presentation/widgets/workspace_ui.dart';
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

class _LogTimeForm extends StatefulWidget {
  const _LogTimeForm({required this.clients});
  final List<String> clients;
  @override
  State<_LogTimeForm> createState() => _LogTimeFormState();
}

class _LogTimeFormState extends State<_LogTimeForm> {
  static const _durations = [15, 30, 45, 60, 90, 120, 180, 240];
  final _title = TextEditingController();
  late final _options = [...widget.clients, adminClient];
  int _client = 0, _duration = 3;
  bool _billable = true;
  DateTime _date = DateTime.now();

  bool get _admin => _options[_client] == adminClient;

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  void _save() {
    if (_title.text.trim().isEmpty) {
      return designToast(
        context,
        context.tr('individual.time_entry.need_title'),
      );
    }
    Navigator.pop<TimeDraft>(context, (
      title: _title.text.trim(),
      client: _admin ? null : _options[_client],
      minutes: _durations[_duration],
      date: _date,
      billable: !_admin && _billable,
    ));
  }

  @override
  Widget build(BuildContext context) {
    final day = MaterialLocalizations.of(context).formatMediumDate(_date);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        DesignField(
          label: context.tr('individual.time_entry.what'),
          hint: context.tr('individual.focus_session'),
          controller: _title,
          autofocus: true,
        ),
        DesignLabel(context.tr('individual.time_entry.client')),
        DesignChoices(
          items: _options,
          selected: _client,
          onChanged: (i) => setState(() => _client = i),
        ),
        DesignLabel(context.tr('individual.time_entry.duration')),
        DesignChoices(
          items: [for (final m in _durations) timeHours(context, m)],
          selected: _duration,
          onChanged: (i) => setState(() => _duration = i),
        ),
        DesignTile(
          title: context.tr('individual.time_entry.date'),
          subtitle: day,
          icon: TmsIcons.calendar,
          onTap: () async {
            final picked = await pickWorkspaceDate(context, _date);
            if (picked != null && mounted) setState(() => _date = picked);
          },
        ),
        if (!_admin)
          SwitchListTile.adaptive(
            contentPadding: EdgeInsets.zero,
            title: Text(context.tr('individual.billable')),
            value: _billable,
            onChanged: (v) => setState(() => _billable = v),
          ),
        DesignButton(
          context.tr('individual.time_entry.save'),
          onPressed: _save,
        ),
      ],
    );
  }
}
