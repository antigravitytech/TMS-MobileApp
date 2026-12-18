/// A person the diary can name: a child an item is for, or the member who
/// checks it. Mock members have no account [id] and are matched by name.
typedef SchoolChild = ({String name, String? id, String? photo});

/// The diary's item kinds in the order the Add to school sheet shows them,
/// matching the web form. Codes are data; the UI translates `school.type_*`.
const schoolKinds = [
  'hw',
  'test',
  'pta',
  'event',
  'form',
  'fees',
  'buy',
  'report',
];

/// Kinds that carry a subject, and kinds that happen at a time and place.
const schoolSubjectKinds = {'hw', 'test'};
const schoolMeetingKinds = {'pta', 'event'};

/// How many title ideas each kind offers (`school.ideas.<kind>.<n>`).
const schoolIdeaCounts = {
  'hw': 4,
  'test': 4,
  'pta': 3,
  'event': 5,
  'form': 3,
  'fees': 4,
  'buy': 4,
  'report': 3,
};

/// How many subjects the sheet offers (`school.subjects.<n>`).
const schoolSubjectCount = 11;

/// Why a school item wasn't saved, or that it was.
enum SchoolAddOutcome { added, needTitle, invalidAmount, failed }

/// A new school item, as the web Add to school form collects it. Fields
/// that don't apply to [type] are dropped by [normalized].
class SchoolDraft {
  const SchoolDraft({
    required this.type,
    required this.title,
    this.child,
    this.subject = '',
    this.due,
    this.time,
    this.place = '',
    this.amount,
    this.checker,
    this.note = '',
  });

  final String type, title, subject, place, note;

  /// Null for the whole family.
  final SchoolChild? child;

  /// Who confirms it's done; null when no check is needed.
  final SchoolChild? checker;
  final DateTime? due;

  /// 24-hour `HH:mm`, for PTA meetings and events.
  final String? time;

  /// Naira, for fees.
  final num? amount;

  bool get hasSubject => schoolSubjectKinds.contains(type);
  bool get isMeeting => schoolMeetingKinds.contains(type);
  bool get isFees => type == 'fees';

  /// Trimmed, with only the fields [type] uses.
  SchoolDraft normalized() => SchoolDraft(
    type: type,
    title: title.trim(),
    child: child,
    subject: hasSubject ? subject.trim() : '',
    due: due,
    time: isMeeting ? time : null,
    place: isMeeting ? place.trim() : '',
    amount: isFees ? amount : null,
    checker: checker,
    note: note.trim(),
  );
}
