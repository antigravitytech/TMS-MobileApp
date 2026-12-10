import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/design/design_tokens.dart';
import '../../../../shared/design/design_widgets.dart';
import '../../../../shared/design/tms_icons.dart';
import '../../../../shared/widgets/tms_button.dart';
import '../../../authentication/domain/account.dart';
import '../../../authentication/presentation/widgets/account_action_form.dart';
import '../../application/report_log.dart';
import 'report_log_fields.dart';

/// Logs one occurrence of a report routine: one input per routine field,
/// optional images in text answers and attached files, as on the web.
Future<void> showReportLogSheet(BuildContext context, ReportLogTarget target) =>
    designSheet<void>(
      context,
      title: '',
      builder: (_) => ReportLogPanel(target),
    );

String reportError(BuildContext context, Object error) =>
    error is AccountFailure
    ? accountErrorMessage(context, error)
    : context.tr('network.errors.unknown');

/// The report form itself, in Home's sheet or inline on the Reports tab.
/// Without [onSent] it closes its sheet once the report is logged.
class ReportLogPanel extends ConsumerWidget {
  const ReportLogPanel(this.target, {super.key, this.onSent});

  final ReportLogTarget target;
  final VoidCallback? onSent;

  @override
  Widget build(BuildContext context, WidgetRef ref) =>
      switch (ref.watch(reportFormProvider(target.routineId))) {
        AsyncData(:final value) => _ReportLogForm(target, value, onSent),
        AsyncError(:final error) => Padding(
          padding: const EdgeInsets.symmetric(vertical: DesignSpace.section),
          child: Column(
            spacing: DesignSpace.item,
            children: [
              Text(
                reportError(context, error),
                textAlign: TextAlign.center,
                style: TextStyle(color: context.muted),
              ),
              TextButton(
                onPressed: () =>
                    ref.invalidate(reportFormProvider(target.routineId)),
                child: Text(context.tr('common.try_again')),
              ),
            ],
          ),
        ),
        _ => const Padding(
          padding: EdgeInsets.symmetric(vertical: 48),
          child: Center(child: CircularProgressIndicator()),
        ),
      };
}

class _ReportLogForm extends ConsumerWidget {
  const _ReportLogForm(this.target, this.form, this.onSent);

  final ReportLogTarget target;
  final ReportForm form;
  final VoidCallback? onSent;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = reportLogProvider(target);
    final log = ref.watch(provider);
    final notifier = ref.read(provider.notifier);
    final locale = context.locale.toString();
    final day = DateTime.parse(target.date);
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final late = day.isBefore(today);
    final missing = log.tried ? notifier.missing(form) : const <String>{};

    Future<void> submit() async {
      FocusScope.of(context).unfocus();
      try {
        final result = await notifier.submit(
          form,
          NumberFormat.decimalPattern(locale),
        );
        if (!context.mounted || result != ReportLogResult.sent) return;
        designToast(
          context,
          late
              ? context.tr(
                  'report_log.logged_late',
                  namedArgs: {'date': DateFormat.MMMd(locale).format(day)},
                )
              : context.tr('report_log.logged'),
        );
        if (onSent case final sent?) {
          sent();
        } else {
          Navigator.of(context).pop();
        }
      } catch (error) {
        if (context.mounted) designToast(context, reportError(context, error));
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: DesignSpace.field,
      children: [
        _Heading(form: form, day: day, today: today),
        if (late) const _CatchUp(),
        if (form.fields.isEmpty)
          Text(
            context.tr('report_log.no_fields'),
            style: TextStyle(color: context.muted),
          ),
        for (final field in form.fields)
          ReportFieldInput(
            key: ValueKey(field.id),
            field: field,
            value: log.answers[field.id] ?? '',
            enabled: !log.saving,
            error: missing.contains(field.id)
                ? context.tr('report_log.required')
                : null,
            onChanged: (value) => notifier.setAnswer(field.id, value),
            onImage: notifier.addImage,
          ),
        if (form.allowAttachments) ...[
          _AttachButton(
            uploading: log.uploading,
            onPressed: log.saving
                ? null
                : () async {
                    try {
                      final failed = await notifier.attachFiles();
                      if (failed.isNotEmpty && context.mounted) {
                        designToast(
                          context,
                          context.tr(
                            'report_log.upload_failed',
                            namedArgs: {'names': failed.join(', ')},
                          ),
                        );
                      }
                    } catch (error) {
                      if (context.mounted) {
                        designToast(context, reportError(context, error));
                      }
                    }
                  },
          ),
          for (final (index, file) in log.files.indexed)
            _FileRow(
              name: file.name,
              onRemove: log.saving ? null : () => notifier.removeFile(index),
            ),
        ],
        const SizedBox(height: DesignSpace.label),
        TmsButton(
          label: context.tr(late ? 'report_log.log_late' : 'report_log.submit'),
          busy: log.saving,
          trailingIcon: TmsIcons.send,
          onPressed: log.uploading || form.fields.isEmpty ? null : submit,
        ),
      ],
    );
  }
}

/// The routine's icon, title and "Today · due 5:00 pm".
class _Heading extends StatelessWidget {
  const _Heading({required this.form, required this.day, required this.today});

  final ReportForm form;
  final DateTime day, today;

  @override
  Widget build(BuildContext context) {
    final locale = context.locale.toString();
    final dayLabel = day == today
        ? context.tr('report_log.today')
        : DateFormat.MMMd(locale).format(day);
    final due = form.dueTime?.split(':').map(int.tryParse).toList();
    final time = due != null && due.length == 2 && !due.contains(null)
        ? DateFormat.jm(
            locale,
          ).format(DateTime(day.year, day.month, day.day, due[0]!, due[1]!))
        : null;
    return Row(
      spacing: DesignSpace.item,
      children: [
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: DesignColor.amber.withValues(alpha: .12),
            border: Border.all(color: DesignColor.amber.withValues(alpha: .24)),
            borderRadius: BorderRadius.circular(14),
          ),
          child: const Icon(TmsIcons.report, color: DesignColor.amber),
        ),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 2,
            children: [
              Text(
                form.title,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(
                time == null
                    ? dayLabel
                    : context.tr(
                        'report_log.due_line',
                        namedArgs: {'day': dayLabel, 'time': time},
                      ),
                style: TextStyle(fontSize: 13, color: context.muted),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _CatchUp extends StatelessWidget {
  const _CatchUp();

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
    decoration: BoxDecoration(
      color: DesignColor.amber.withValues(alpha: .12),
      border: Border.all(color: DesignColor.amber.withValues(alpha: .35)),
      borderRadius: BorderRadius.circular(12),
    ),
    child: Row(
      spacing: DesignSpace.label,
      children: [
        const Icon(TmsIcons.history, size: 18, color: DesignColor.amber),
        Expanded(
          child: Text(
            context.tr('report_log.catch_up'),
            style: const TextStyle(fontSize: 13.5),
          ),
        ),
      ],
    ),
  );
}

class _AttachButton extends StatelessWidget {
  const _AttachButton({required this.uploading, required this.onPressed});

  final bool uploading;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => OutlinedButton.icon(
    onPressed: uploading ? null : onPressed,
    icon: uploading
        ? const SizedBox.square(
            dimension: 16,
            child: CircularProgressIndicator(strokeWidth: 2),
          )
        : const Icon(TmsIcons.attachment, size: 18),
    label: Text(
      context.tr(
        uploading ? 'report_log.uploading' : 'report_log.attach_optional',
      ),
    ),
    style: OutlinedButton.styleFrom(
      minimumSize: const Size.fromHeight(50),
      foregroundColor: context.foreground,
      side: BorderSide(color: context.outline),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
      textStyle: Theme.of(
        context,
      ).textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w500),
    ),
  );
}

class _FileRow extends StatelessWidget {
  const _FileRow({required this.name, required this.onRemove});

  final String name;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.only(left: 12),
    decoration: BoxDecoration(
      color: context.background,
      borderRadius: BorderRadius.circular(12),
    ),
    child: Row(
      spacing: DesignSpace.label,
      children: [
        const Icon(TmsIcons.attachment, size: 16, color: DesignColor.purple),
        Expanded(
          child: Text(
            name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 13.5),
          ),
        ),
        IconButton(
          tooltip: context.tr('report_log.remove', namedArgs: {'name': name}),
          icon: Icon(TmsIcons.close, size: 16, color: context.muted),
          onPressed: onRemove,
        ),
      ],
    ),
  );
}
