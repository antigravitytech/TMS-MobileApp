import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/environment.dart';
import '../../admin/application/routine_dates.dart';
import '../../admin/domain/admin.dart';
import '../../approvals/application/approvals_controller.dart';
import '../../attendance/application/attendance_controller.dart';
import '../../attendance/domain/attendance.dart';
import '../../projects/application/projects_controller.dart';
import '../../authentication/application/account_session.dart';
import '../../birthdays/application/birthdays_controller.dart';
import '../../journal/application/journal_controller.dart';
import '../../journal/domain/note.dart';
import '../../tasks/application/tasks_controller.dart';
import '../../tasks/domain/task.dart';
import '../../workspace/application/local_workspaces.dart';
import '../../workspace/domain/workspace_kind.dart';
import '../data/meetings_repository.dart';
import '../domain/calendar_item.dart';
import 'calendar_people.dart';
import 'calendar_feed.dart';
import 'dart:async';

/// Meetings in the open workspace, with the actions people take on them.
final meetingsProvider =
    AsyncNotifierProvider.autoDispose<MeetingsController, List<Meeting>>(
      MeetingsController.new,
      retry: (_, _) => null,
    );

class MeetingsController extends AsyncNotifier<List<Meeting>> {
  MeetingsRepository get _repository => ref.read(meetingsRepositoryProvider);
  Future<CalendarPeople> get _people => ref.read(calendarPeopleProvider.future);

  @override
  Future<List<Meeting>> build() async {
    final repository = ref.watch(meetingsRepositoryProvider);
    if (!repository.supported) return const [];
    if (ref.watch(environmentProvider).isLive) {
      final timer = Timer(const Duration(seconds: 30), ref.invalidateSelf);
      ref.onDispose(timer.cancel);
    }
    final people = await ref.watch(calendarPeopleProvider.future);
    return guardSession(ref, () => repository.list(people));
  }

  Future<Meeting> book(MeetingDraft draft, {String? conversationId}) async {
    final people = await _people;
    final meeting = await guardSession(
      ref,
      () => _repository.book(people, draft, conversationId: conversationId),
    );
    if (ref.mounted) {
      ref.invalidate(calendarFeedProvider);
      state = AsyncData([...?state.value, meeting]);
    }
    return meeting;
  }

  Future<Meeting> respond(Meeting meeting, MeetingResponse response) async {
    final people = await _people;
    return _replace(() => _repository.respond(people, meeting, response));
  }

  Future<Meeting> suggest(
    Meeting meeting, {
    required DateTime start,
    required DateTime end,
    required String note,
  }) async {
    final people = await _people;
    return _replace(
      () => _repository.suggest(
        people,
        meeting,
        start: start,
        end: end,
        note: note,
      ),
    );
  }

  Future<Meeting> resolveProposal(
    Meeting meeting, {
    required bool accept,
  }) async {
    final people = await _people;
    return _replace(
      () => _repository.resolveProposal(people, meeting, accept: accept),
    );
  }

  Future<Meeting> cancel(Meeting meeting) async {
    final people = await _people;
    return _replace(() => _repository.cancel(people, meeting));
  }

  Future<Meeting> _replace(Future<Meeting> Function() write) async {
    final updated = await guardSession(ref, write);
    if (ref.mounted) {
      ref.invalidate(calendarFeedProvider);
      state = AsyncData([
        for (final m in state.value ?? const <Meeting>[])
          m.id == updated.id ? updated : m,
      ]);
    }
    return updated;
  }
}

/// Free start times for [length] on [day], inside working hours and clear
/// of [busy] meetings. Weekends have none.
List<DateTime> freeSlots(
  DateTime day,
  Duration length,
  Iterable<Meeting> busy, {
  DateTime? now,
}) {
  if (day.weekday >= DateTime.saturday) return const [];
  final open = DateTime(day.year, day.month, day.day, 9);
  final close = DateTime(day.year, day.month, day.day, 17);
  final taken = busy.where((m) => !m.cancelled).toList();
  final slots = <DateTime>[];
  for (
    var start = open;
    !start.add(length).isAfter(close);
    start = start.add(const Duration(minutes: 30))
  ) {
    final end = start.add(length);
    if (now != null && !start.isAfter(now)) continue;
    final clash = taken.any(
      (m) => start.isBefore(m.end) && end.isAfter(m.start),
    );
    if (!clash) slots.add(start);
  }
  return slots;
}

/// Sections whose record date is when something happens, so they belong on
/// the calendar.
const calendarSections = {
  WorkspaceSection.school,
  WorkspaceSection.bills,
  WorkspaceSection.plans,
  WorkspaceSection.errands,
  WorkspaceSection.chores,
  WorkspaceSection.services,
  WorkspaceSection.meetings,
  WorkspaceSection.sessions,
  WorkspaceSection.passes,
  WorkspaceSection.programme,
  WorkspaceSection.prep,
  WorkspaceSection.actions,
  WorkspaceSection.invoices,
  WorkspaceSection.proposals,
  WorkspaceSection.gigs,
  WorkspaceSection.issues,
  WorkspaceSection.vendors,
};

/// Everything with a date, from each feature. A source that fails or is
/// still loading is left out, so the rest still shows.
final calendarItemsProvider =
    Provider.autoDispose<({List<CalendarItem> items, bool loading})>((ref) {
      final live = ref.watch(environmentProvider).isLive;
      final space = live
          ? null
          : ref.watch(localWorkspacesProvider).value?.active;
      final business =
          live || space == null || space.kind == WorkspaceKind.business;
      final meetings = ref.watch(meetingsProvider);
      final notes = ref.watch(journalProvider);
      final birthdays = ref.watch(birthdaysProvider);
      final tasks = business
          ? ref.watch(tasksListProvider(TaskScope.mine))
          : null;
      final reviews = business ? ref.watch(approvalsProvider) : null;
      final projects = business ? ref.watch(projectsProvider).value : null;
      final routines = ref.watch(myRoutineDatesProvider).value;
      final clocks = ref.watch(attendanceHistoryProvider).value;
      final month = ref.watch(attendanceMonthProvider).value;
      final now = DateTime.now();
      final items = <CalendarItem>[
        for (final m in meetings.value ?? const <Meeting>[])
          CalendarItem(
            id: m.id,
            kind: CalendarKind.meeting,
            title: m.title,
            start: m.start,
            end: m.end,
            detail: m.location,
            meeting: m,
          ),
        for (final n in notes.value ?? const <JournalNote>[])
          if (n.remindAt case final at?)
            CalendarItem(
              id: 'note-${n.id}',
              kind: CalendarKind.reminder,
              title: n.title.trim().isEmpty ? n.body : n.title,
              start: at,
              note: n,
            ),
        for (final t in tasks?.value?.tasks ?? const <TaskItem>[])
          if (t.due case final due? when !t.done)
            CalendarItem(
              id: 'task-${t.id}',
              kind: CalendarKind.task,
              title: t.title,
              start: due,
              allDay: true,
              detail: t.project,
              task: t,
            ),
        for (final t in reviews?.value?.tasks ?? const <TaskItem>[])
          if ((t.submittedAt ?? t.due) case final at?)
            CalendarItem(
              id: 'review-${t.id}',
              kind: CalendarKind.review,
              title: t.title,
              start: at,
              allDay: true,
              detail: t.assignee?.name ?? '',
              task: t,
            ),
        for (final r in routines ?? const <RoutineDue>[])
          CalendarItem(
            id: 'rt-${r.routineId}-${r.at.toIso8601String()}',
            kind: CalendarKind.routine,
            title: r.title,
            start: r.at,
            detail: r.overdue ? 'overdue' : '',
            routine: r.kind,
          ),
        if (birthdays.value case final calendar?) ...[
          for (final p in calendar.members)
            _birthday('bd-${p.id}', p.name, p.daysAway),
          for (final e in calendar.entries)
            _birthday('bde-${e.id}', e.name, e.daysAway),
        ],
        for (final p in projects ?? const [])
          if (p.milestone case final m?)
            CalendarItem(
              id: 'ms-${p.id}',
              kind: CalendarKind.milestone,
              title: m.name,
              start: m.due,
              allDay: true,
              detail: p.name,
              recordId: p.id,
            ),
        for (final r in clocks ?? const <AttendanceRecord>[])
          CalendarItem(
            id: 'clock-${r.date.toIso8601String()}',
            kind: CalendarKind.clock,
            title: r.place,
            start: r.clockIn,
            end: r.clockOut,
          ),
        for (final (day, status)
            in month?.days ?? const <(DateTime, DayStatus)>[])
          if (status == DayStatus.holiday &&
              !fixedHolidays.any((h) => h.$1 == day.month && h.$2 == day.day))
            CalendarItem(
              id: 'hol-${day.toIso8601String()}',
              kind: CalendarKind.holiday,
              title: '',
              start: day,
              allDay: true,
            ),
        for (final year in [now.year, now.year + 1])
          for (final (m, d, name) in fixedHolidays)
            CalendarItem(
              id: 'hol-$year-$m-$d',
              kind: CalendarKind.holiday,
              title: name,
              start: DateTime(year, m, d),
              allDay: true,
            ),
        for (final r in space?.records ?? const [])
          if (r.date case final date? when calendarSections.contains(r.section))
            CalendarItem(
              id: 'rec-${r.id}',
              kind: CalendarKind.plan,
              title: r.title,
              start: date,
              allDay: date.hour == 0 && date.minute == 0,
              detail: r.person,
              section: r.section,
              recordId: r.id,
            ),
      ]..sort((a, b) => a.start.compareTo(b.start));
      return (
        items: items,
        loading: meetings.isLoading || notes.isLoading || birthdays.isLoading,
      );
    });

CalendarItem _birthday(String id, String name, int daysAway) {
  final now = DateTime.now();
  return CalendarItem(
    id: id,
    kind: CalendarKind.birthday,
    title: name,
    start: DateTime(now.year, now.month, now.day + daysAway),
    allDay: true,
    person: name,
  );
}
