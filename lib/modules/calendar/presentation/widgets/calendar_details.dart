import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:auto_route/auto_route.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/services/browser_service.dart';
import '../../../../router/tms_routes.dart';
import '../../../admin/domain/admin.dart' show RoutineKind;
import '../../../../shared/design/design_tokens.dart';
import '../../../../shared/design/design_widgets.dart';
import '../../../../shared/design/tms_icons.dart';
import '../../../../shared/kit/kit.dart';
import '../../../../shared/widgets/tms_chip.dart';
import '../../../../shared/widgets/tms_confirm_dialog.dart';
import '../../../journal/application/journal_controller.dart';
import '../../../tasks/data/tasks_repository.dart';
import '../../../projects/application/project_detail_controller.dart';
import '../../../journal/domain/note.dart';
import '../../../journal/data/journal_repository.dart';
import '../../../tasks/application/tasks_controller.dart';
import '../../../tasks/presentation/tasks_screen.dart' show taskErrorMessage;
import '../../../workspace/presentation/widgets/workspace_ui.dart';
import '../../application/calendar_controller.dart';
import '../../application/calendar_people.dart';
import '../../application/calendar_feed.dart';
import '../../../../core/config/environment.dart';
import '../../domain/calendar_item.dart';
import 'calendar_ui.dart';
import 'book_meeting_sheet.dart';
import 'reminder_sheet.dart';
import '../../../../shared/widgets/tms_avatar.dart';

part 'meeting_details.dart';

/// Opens what a calendar row points at: a sheet for meetings and reminders,
/// or the owning feature for everything else.
Future<void> showCalendarDetails(
  BuildContext context,
  CalendarItem item,
) async {
  switch (item.kind) {
    case CalendarKind.meeting:
      await designSheet<void>(
        context,
        title: '',
        builder: (_) => _MeetingDetails(id: item.meeting?.id ?? item.recordId!),
      );
    case CalendarKind.reminder:
      final scope = ProviderScope.containerOf(context, listen: false);
      JournalNote? note = item.note;
      if (note == null) {
        try {
          note = await scope
              .read(journalRepositoryProvider)
              .byId(item.recordId!);
        } catch (error) {
          if (context.mounted) {
            designToast(context, taskErrorMessage(context, error));
          }
          return;
        }
      }
      if (!context.mounted) return;
      final reminder = note;
      final next = await designSheet<_ReminderNext>(
        context,
        title: '',
        builder: (_) => _ReminderDetails(item: item, note: reminder),
      );
      if (!context.mounted) return;
      switch (next) {
        case _ReminderNext.edit:
          await showReminderSheet(context, day: item.start, note: reminder);
        case _ReminderNext.journal:
          TmsRoute.journal.open(context);
        case null:
          break;
      }
    case CalendarKind.review when item.recordId != null:
    case CalendarKind.task:
      final container = ProviderScope.containerOf(context, listen: false);
      try {
        final task =
            item.task ??
            await container.read(tasksRepositoryProvider).byId(item.recordId!);
        if (!context.mounted) return;
        container.read(openedTaskProvider.notifier).open(task);
      } catch (error) {
        if (context.mounted) {
          designToast(context, taskErrorMessage(context, error));
        }
        return;
      }
      TmsRoute.task.open(context);
    case CalendarKind.review:
      TmsRoute.approvals.open(context);
    case CalendarKind.routine:
      (item.routine == RoutineKind.task ? TmsRoute.tasks : TmsRoute.reports)
          .open(context);
    case CalendarKind.birthday:
      TmsRoute.birthdays.open(context);
    case CalendarKind.plan:
      item.section?.open(context, recordId: item.recordId);
    case CalendarKind.project:
    case CalendarKind.milestone:
      // A milestone's record is its project; its subtitle is the project name.
      if (item.recordId case final project?) {
        ProviderScope.containerOf(context, listen: false)
            .read(openedProjectProvider.notifier)
            .open(
              project,
              item.kind == CalendarKind.milestone ? item.detail : item.title,
            );
        TmsRoute.project.open(context);
      } else {
        TmsRoute.projects.open(context);
      }
    case CalendarKind.clock:
      TmsRoute.attendance.open(context);
    case CalendarKind.holiday:
      break;
  }
}

/// The sheet's heading: the kind badge, title and when.
class _Heading extends StatelessWidget {
  const _Heading({
    required this.kind,
    required this.title,
    this.when,
    this.tag,
  });
  final CalendarKind kind;
  final String title;
  final String? when;
  final Widget? tag;
  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: 14,
    children: [
      CalendarKindBadge(kind, size: 48),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 4,
          children: [
            Text(
              title,
              style: const TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.w700,
                letterSpacing: -.3,
              ),
            ),
            if (when != null) DesignLabel(when!),
            if (tag != null)
              Padding(padding: const EdgeInsets.only(top: 4), child: tag),
          ],
        ),
      ),
    ],
  );
}

/// What to do after the reminder sheet closes.
enum _ReminderNext { edit, journal }

class _ReminderDetails extends ConsumerWidget {
  const _ReminderDetails({required this.item, required this.note});
  final JournalNote note;
  final CalendarItem item;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    Future<void> clear(String toast) async {
      try {
        await ref
            .read(journalProvider.notifier)
            .clearReminder(note, dismiss: toast == 'calendar.reminder.done');
        if (!context.mounted) return;
        ref.invalidate(calendarFeedProvider);
        if (!context.mounted) return;
        Navigator.pop(context);
        designToast(context, context.tr(toast));
      } catch (error) {
        if (context.mounted) {
          designToast(context, taskErrorMessage(context, error));
        }
      }
    }

    final passed = item.recordId == null
        ? item.start.isBefore(DateTime.now())
        : item.status == 'fired';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 16,
      children: [
        _Heading(
          kind: CalendarKind.reminder,
          title: item.title,
          when:
              '${calendarDay(context, item.start)} · ${calendarTime(context, item.start)}',
        ),
        if (note.body.trim().isNotEmpty && note.body.trim() != item.title)
          Text(note.body, style: TextStyle(color: context.muted, height: 1.45)),
        DesignButton(
          context.tr('calendar.reminder.mark_done'),
          icon: TmsIcons.checkCircle,
          onPressed: passed ? () => clear('calendar.reminder.done') : null,
        ),
        Row(
          spacing: 10,
          children: [
            Expanded(
              child: DesignButton(
                context.tr('calendar.reminder.edit'),
                icon: TmsIcons.edit,
                secondary: true,
                onPressed: () => Navigator.pop(context, _ReminderNext.edit),
              ),
            ),
            Expanded(
              child: DesignButton(
                context.tr('calendar.reminder.open_journal'),
                icon: TmsIcons.note,
                secondary: true,
                onPressed: () => Navigator.pop(context, _ReminderNext.journal),
              ),
            ),
          ],
        ),
        TextButton.icon(
          onPressed: () => clear('calendar.reminder.removed'),
          style: TextButton.styleFrom(foregroundColor: DesignColor.red),
          icon: const Icon(TmsIcons.delete, size: 18),
          label: Text(context.tr('calendar.reminder.remove')),
        ),
      ],
    );
  }
}
