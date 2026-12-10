part of '../reports_screen.dart';

/// Today's report with one input per routine question, blockers included,
/// as in Home's report form. Live reports that can be logged use that form
/// itself; this one serves previews and reports that can't be sent.
class _ReportForm extends ConsumerStatefulWidget {
  const _ReportForm({super.key, required this.report});
  final DailyReport report;
  @override
  ConsumerState<_ReportForm> createState() => _ReportFormState();
}

class _ReportFormState extends ConsumerState<_ReportForm> {
  late final answers = <String, String>{...widget.report.draft};
  bool sending = false;

  DailyReport get report => widget.report;

  bool get _ready => report.fields.every(
    (f) => !f.required || (answers[f.id]?.trim().isNotEmpty ?? false),
  );

  String? get _submissionMessage {
    if (sending) return 'reports.submission_sending';
    if (!report.canLog) {
      return switch (report.submissionRestriction) {
        ReportSubmissionRestriction.notOpen => 'reports.submission_not_open',
        ReportSubmissionRestriction.closed => 'reports.submission_closed',
        ReportSubmissionRestriction.missed => 'reports.submission_missed',
        ReportSubmissionRestriction.noOccurrence =>
          'reports.submission_no_occurrence',
        ReportSubmissionRestriction.unavailable ||
        null => 'reports.submission_unavailable',
      };
    }
    return _ready ? null : 'reports.submission_required_answers';
  }

  String? _formattedDueTime(BuildContext context) {
    final match = RegExp(
      r'^([01]\d|2[0-3]):([0-5]\d)(?::[0-5]\d(?:\.\d+)?)?$',
    ).firstMatch(report.dueTime.trim());
    if (match == null) return null;
    return TimeOfDay(
      hour: int.parse(match[1]!),
      minute: int.parse(match[2]!),
    ).format(context);
  }

  Future<void> _send() async {
    setState(() => sending = true);
    final values = <String, Object>{
      for (final f in report.fields)
        if (answers[f.id]?.trim() case final v? when v.isNotEmpty)
          f.id: switch (f.type) {
            'number' => num.tryParse(v) ?? v,
            'rating' => int.tryParse(v) ?? v,
            _ => v,
          },
    };
    try {
      await ref.read(dailyReportProvider.notifier).send(values);
    } catch (error) {
      if (mounted) designToast(context, taskErrorMessage(context, error));
    } finally {
      if (mounted) setState(() => sending = false);
    }
  }

  Widget _field(ReportField f, {String? hint}) => switch (f.type) {
    'choice' || 'rating' => Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final option
            in f.type == 'rating' ? const ['1', '2', '3', '4', '5'] : f.options)
          TmsChip(
            label: option,
            selected: answers[f.id] == option,
            onTap: () => setState(() => answers[f.id] = option),
          ),
      ],
    ),
    _ => _ReportInput(
      initialValue: answers[f.id],
      hint: hint,
      lines: f.type == 'long' ? 3 : 1,
      onChanged: (v) => setState(() => answers[f.id] = v),
    ),
  };

  @override
  Widget build(BuildContext context) {
    final reviewer = report.reviewer;
    final dueTime = _formattedDueTime(context);
    final submissionMessage = _submissionMessage;
    // A label sits with its own field; groups are a section apart.
    Widget group(String label, Widget child) =>
        TmsFormSection(label: label, child: child);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: DesignSpace.section,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: DesignColor.teal.withValues(alpha: .12),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: DesignColor.teal.withValues(alpha: .25),
                ),
              ),
              child: const Icon(
                TmsIcons.edit,
                color: DesignColor.teal,
                size: 22,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    report.title,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (reviewer.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      context.tr(
                        'reports.for_name',
                        namedArgs: {'name': reviewer},
                      ),
                      style: TextStyle(color: context.muted, fontSize: 12),
                    ),
                  ],
                ],
              ),
            ),
            if (dueTime != null)
              Flexible(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: DesignColor.amber.withValues(alpha: .15),
                    borderRadius: BorderRadius.circular(7),
                  ),
                  child: Text(
                    context.tr(
                      'reports.due_at_workspace_time',
                      namedArgs: {'time': dueTime},
                    ),
                    style: const TextStyle(
                      fontSize: 11,
                      color: DesignColor.amber,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
          ],
        ),
        for (final f in report.fields)
          group(
            f.label,
            _field(
              f,
              hint: f.role == ReportRole.plan
                  ? context.tr('reports.tomorrows_focus')
                  : null,
            ),
          ),
        if (submissionMessage != null)
          Semantics(
            liveRegion: true,
            child: DesignLabel(context.tr(submissionMessage)),
          ),
        TmsButton(
          label: context.tr('reports.send_report'),
          onPressed: submissionMessage == null ? _send : null,
        ),
      ],
    );
  }
}
