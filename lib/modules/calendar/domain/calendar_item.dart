import '../../admin/domain/admin.dart' show RoutineKind;
import '../../journal/domain/note.dart';
import '../../tasks/domain/task.dart';
import '../../workspace/domain/workspace_kind.dart';

/// What a calendar row is. The order is the filter chips' order.
enum CalendarKind {
  meeting,
  reminder,
  task,
  review,
  routine,
  birthday,
  plan,
  milestone,
  clock,
  holiday,
}

/// Nigeria's fixed-date public holidays, which the backend also seeds.
/// Moveable feasts come from the workspace's attendance calendar.
/// The third value is the holiday's catalog key under `calendar.holidays`.
const fixedHolidays = [
  (1, 1, 'new_year'),
  (5, 1, 'workers'),
  (6, 12, 'democracy'),
  (10, 1, 'independence'),
  (12, 25, 'christmas'),
  (12, 26, 'boxing'),
];

enum MeetingStatus { pending, confirmed, declined, cancelled }

enum MeetingResponse { pending, accepted, declined }

/// A time someone suggested instead of the booked one.
typedef MeetingProposal = ({
  String by,
  DateTime start,
  DateTime end,
  String note,
});

class Meeting {
  const Meeting({
    required this.id,
    required this.title,
    required this.start,
    required this.end,
    required this.organizer,
    required this.people,
    this.location = '',
    this.link = '',
    this.note = '',
    this.cancelled = false,
    this.proposal,
  });

  final String id, title, organizer, location, link, note;
  final DateTime start, end;

  /// Everyone invited, including me, by name, with their answer.
  final Map<String, MeetingResponse> people;
  final bool cancelled;
  final MeetingProposal? proposal;

  MeetingStatus get status {
    if (cancelled) return MeetingStatus.cancelled;
    final answers = people.values;
    if (answers.isNotEmpty &&
        answers.every((a) => a == MeetingResponse.declined)) {
      return MeetingStatus.declined;
    }
    if (answers.any((a) => a == MeetingResponse.accepted)) {
      return MeetingStatus.confirmed;
    }
    return MeetingStatus.pending;
  }

  Meeting copyWith({
    DateTime? start,
    DateTime? end,
    Map<String, MeetingResponse>? people,
    bool? cancelled,
    MeetingProposal? Function()? proposal,
  }) => Meeting(
    id: id,
    title: title,
    start: start ?? this.start,
    end: end ?? this.end,
    organizer: organizer,
    people: people ?? this.people,
    location: location,
    link: link,
    note: note,
    cancelled: cancelled ?? this.cancelled,
    proposal: proposal == null ? this.proposal : proposal(),
  );
}

typedef MeetingDraft = ({
  List<String> people,
  String title,
  DateTime start,
  DateTime end,
  String link,
  String location,
  String note,
});

/// One row on the calendar, from whichever feature owns it.
class CalendarItem {
  const CalendarItem({
    required this.id,
    required this.kind,
    required this.title,
    required this.start,
    this.end,
    this.allDay = false,
    this.detail = '',
    this.meeting,
    this.note,
    this.task,
    this.section,
    this.recordId,
    this.person,
    this.routine,
  });

  final String id, title;
  final CalendarKind kind;
  final DateTime start;
  final DateTime? end;
  final bool allDay;

  /// A short line under the title, such as a project or a place.
  final String detail;

  final Meeting? meeting;
  final JournalNote? note;
  final TaskItem? task;
  final WorkspaceSection? section;
  final String? recordId;

  /// Whose birthday it is.
  final String? person;

  /// A routine's kind: a report opens Reports, a task opens Tasks.
  final RoutineKind? routine;

  bool on(DateTime day) =>
      start.year == day.year &&
      start.month == day.month &&
      start.day == day.day;
}
