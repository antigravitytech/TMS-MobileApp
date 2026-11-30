enum MemberRole { owner, admin, member }

enum MemberStatus { active, invited, suspended }

/// Someone in the workspace, or a pending invite.
class WorkspaceMember {
  const WorkspaceMember({
    required this.id,
    required this.name,
    required this.email,
    required this.role,
    required this.status,
    this.jobTitle = '',
    this.team = '',
    this.reportsTo = '',
    this.lastActive,
    this.creator = false,
    this.me = false,
  });

  final String id, name, email, jobTitle, team, reportsTo;
  final MemberRole role;
  final MemberStatus status;
  final DateTime? lastActive;

  /// The owner who created the workspace; nobody can change their access.
  final bool creator;
  final bool me;

  bool get invite => status == MemberStatus.invited;
  bool get manager => role != MemberRole.member;

  WorkspaceMember copyWith({MemberRole? role, MemberStatus? status}) =>
      WorkspaceMember(
        id: id,
        name: name,
        email: email,
        role: role ?? this.role,
        status: status ?? this.status,
        jobTitle: jobTitle,
        team: team,
        reportsTo: reportsTo,
        lastActive: lastActive,
        creator: creator,
        me: me,
      );
}

typedef MemberInvite = ({
  String firstName,
  String lastName,
  String email,
  String jobTitle,
  MemberRole role,
});

enum RoutineKind { report, task }

enum RoutineFrequency { daily, weekdays, weekly, monthly }

enum RoutineScope { all, team, person }

enum RoutineFieldType { long, short, number, choice, rating }

/// The full weekday names the backend expects.
const routineWeekdays = [
  'Monday',
  'Tuesday',
  'Wednesday',
  'Thursday',
  'Friday',
  'Saturday',
  'Sunday',
];

class RoutineField {
  const RoutineField({
    this.id,
    required this.label,
    this.type = RoutineFieldType.long,
    this.required = true,
    this.options = const [],
  });

  /// Kept on update so old answers still point at this question.
  final String? id;
  final String label;
  final RoutineFieldType type;
  final bool required;
  final List<String> options;
}

/// A recurring report or task.
class Routine {
  const Routine({
    this.id = '',
    required this.title,
    this.kind = RoutineKind.report,
    this.active = true,
    this.scope = RoutineScope.all,
    this.teamId,
    this.teamName = '',
    this.userId,
    this.userName = '',
    this.frequency = RoutineFrequency.weekdays,
    this.weekday,
    this.dueTime = '17:00',
    this.lateAllowed = true,
    this.lateDays = 1,
    this.managerReview = true,
    this.allowAttachments = true,
    this.priority = 'medium',
    this.description = '',
    this.memberCount = 0,
    this.completionRate,
    this.fields = const [],
  });

  /// Empty until the routine is saved.
  final String id;
  final String title;
  final RoutineKind kind;
  final bool active;
  final RoutineScope scope;
  final String? teamId, userId;
  final String teamName, userName;
  final RoutineFrequency frequency;

  /// A full weekday name, for weekly and monthly routines.
  final String? weekday;

  /// `HH:MM` in the workspace's timezone.
  final String dueTime;
  final bool lateAllowed;
  final int lateDays;
  final bool managerReview;
  final bool allowAttachments;
  final String priority, description;
  final int memberCount;

  /// Percent of occurrences logged on time, when known.
  final double? completionRate;
  final List<RoutineField> fields;

  Routine copyWith({bool? active, int? memberCount}) => Routine(
    id: id,
    title: title,
    kind: kind,
    active: active ?? this.active,
    scope: scope,
    teamId: teamId,
    teamName: teamName,
    userId: userId,
    userName: userName,
    frequency: frequency,
    weekday: weekday,
    dueTime: dueTime,
    lateAllowed: lateAllowed,
    lateDays: lateDays,
    managerReview: managerReview,
    allowAttachments: allowAttachments,
    priority: priority,
    description: description,
    memberCount: memberCount ?? this.memberCount,
    completionRate: completionRate,
    fields: fields,
  );

  Routine withId(String value) => Routine(
    id: value,
    title: title,
    kind: kind,
    active: active,
    scope: scope,
    teamId: teamId,
    teamName: teamName,
    userId: userId,
    userName: userName,
    frequency: frequency,
    weekday: weekday,
    dueTime: dueTime,
    lateAllowed: lateAllowed,
    lateDays: lateDays,
    managerReview: managerReview,
    allowAttachments: allowAttachments,
    priority: priority,
    description: description,
    memberCount: memberCount,
    completionRate: completionRate,
    fields: fields,
  );
}

enum RoutineCell { logged, late, waiting, reviewed, missing }

/// Who logged each recent occurrence.
class RoutineLogs {
  const RoutineLogs(this.dates, this.rows);
  final List<DateTime> dates;
  final List<({String name, List<RoutineCell> cells})> rows;
}

/// A team or person a routine can be for: `(id, name)`.
typedef RoutineTarget = (String, String);

class WorkspaceSettings {
  const WorkspaceSettings({
    required this.name,
    this.industry = '',
    this.timezone = 'Africa/Lagos',
    this.start = '09:00',
    this.end = '17:00',
    this.days = const {'Mon', 'Tue', 'Wed', 'Thu', 'Fri'},
    this.confidentialByDefault = false,
    this.points = true,
    this.badges = true,
    this.board = true,
  });

  final String name, industry, timezone, start, end;

  /// Short day names, `Mon` to `Sun`.
  final Set<String> days;
  final bool confidentialByDefault, points, badges, board;

  WorkspaceSettings copyWith({
    String? industry,
    String? timezone,
    String? start,
    String? end,
    Set<String>? days,
    bool? confidentialByDefault,
    bool? points,
    bool? badges,
    bool? board,
  }) => WorkspaceSettings(
    name: name,
    industry: industry ?? this.industry,
    timezone: timezone ?? this.timezone,
    start: start ?? this.start,
    end: end ?? this.end,
    days: days ?? this.days,
    confidentialByDefault: confidentialByDefault ?? this.confidentialByDefault,
    points: points ?? this.points,
    badges: badges ?? this.badges,
    board: board ?? this.board,
  );
}

/// Someone in the reporting-line tree, with the people who report to them.
class OrgNode {
  const OrgNode({
    required this.id,
    required this.name,
    this.jobTitle = '',
    this.children = const [],
  });
  final String id, name, jobTitle;
  final List<OrgNode> children;

  /// Everyone below, at any depth.
  int get size => children.fold(children.length, (n, c) => n + c.size);
}

/// Someone who asked to join through the signup link.
typedef JoinRequest = ({
  String membershipId,
  String name,
  String email,
  String jobTitle,
  bool verified,
});

/// The public signup link, when it's on.
typedef SignupLink = ({bool enabled, String url});

/// What happened to each row of a bulk invite or CSV upload.
typedef BulkResult = ({
  int total,
  List<String> invited,
  List<({int? row, String email, String reason})> skipped,
});
