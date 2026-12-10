import 'project.dart';
import 'project_controls.dart';

enum DeliverableState {
  notStarted('not_started'),
  inProgress('in_progress'),
  submitted('submitted'),
  accepted('accepted'),
  returned('returned'),
  changed('changed'),
  notRecorded('not_recorded'),
  cancelled('cancelled');

  const DeliverableState(this.code);
  final String code;
  static DeliverableState parse(String? code) =>
      values.firstWhere((s) => s.code == code, orElse: () => notStarted);

  /// The owner can send it for review.
  bool get submittable =>
      this == notStarted ||
      this == inProgress ||
      this == returned ||
      this == changed;
}

enum PlanTaskState { todo, doing, blocked, done, cancelled }

typedef PlanNote = ({DateTime at, String text});

/// A file attached as evidence, or an activity line with who did it.
typedef PlanEntry = ({DateTime at, String who, String text});

/// Something someone accepts, like "Design package". Tasks hang off it.
class Deliverable {
  const Deliverable({
    required this.id,
    required this.name,
    required this.owner,
    required this.reviewer,
    this.accept = '',
    this.state = DeliverableState.notStarted,
    this.version = 1,
    this.acceptedVersion,
    this.acceptedBy,
    this.returnReason = '',
    this.due,
    this.evidence = const [],
    this.history = const [],
    this.budget,
    this.submittedBy,
    this.submittedAt,
  });

  /// [owner], [reviewer] and [acceptedBy] are person ids.
  final String id, name, owner, reviewer, accept, returnReason;
  final DeliverableState state;
  final int version;
  final int? acceptedVersion;
  final String? acceptedBy;
  final DateTime? due;
  final List<PlanNote> evidence, history;

  /// The deliverable's share of the budget, in naira, for earned value.
  final double? budget;

  /// Who sent it for review (a person id) and when.
  final String? submittedBy;
  final DateTime? submittedAt;

  Deliverable copyWith({
    DeliverableState? state,
    int? version,
    int? acceptedVersion,
    String? acceptedBy,
    String? returnReason,
    List<PlanNote>? evidence,
    List<PlanNote>? history,
    String? submittedBy,
    DateTime? submittedAt,
  }) => Deliverable(
    id: id,
    name: name,
    owner: owner,
    reviewer: reviewer,
    accept: accept,
    state: state ?? this.state,
    version: version ?? this.version,
    acceptedVersion: acceptedVersion ?? this.acceptedVersion,
    acceptedBy: acceptedBy ?? this.acceptedBy,
    returnReason: returnReason ?? this.returnReason,
    due: due,
    evidence: evidence ?? this.evidence,
    history: history ?? this.history,
    budget: budget,
    submittedBy: submittedBy ?? this.submittedBy,
    submittedAt: submittedAt ?? this.submittedAt,
  );
}

class PlanTask {
  const PlanTask({
    required this.id,
    required this.title,
    required this.deliverable,
    required this.owner,
    required this.start,
    this.duration = 1,
    this.state = PlanTaskState.todo,
    this.effort,
    this.deps = const [],
    this.blocker = '',
    this.taskId,
  });

  final String id, title, deliverable, owner;

  /// The real task this plan row created, which task screens open by id.
  /// Rows saved before plans kept it have none.
  final String? taskId;
  final DateTime start;

  /// Hours of work, spread over the task's working days.
  final double? effort;

  /// Tasks that must finish first.
  final List<String> deps;

  /// What help a blocked task needs.
  final String blocker;

  /// Working days, Monday to Friday.
  final int duration;
  final PlanTaskState state;

  DateTime get end => addWorkingDays(start, duration - 1);

  PlanTask moved(DateTime to) => PlanTask(
    id: id,
    title: title,
    deliverable: deliverable,
    owner: owner,
    start: to,
    duration: duration,
    state: state,
    effort: effort,
    deps: deps,
    blocker: blocker,
    taskId: taskId,
  );
  bool get open =>
      state != PlanTaskState.done && state != PlanTaskState.cancelled;
}

class PlanMilestone {
  const PlanMilestone({
    required this.id,
    required this.name,
    this.date,
    this.deliverables = const [],
  });
  final String id, name;
  final DateTime? date;

  /// Deliverable ids due by this milestone.
  final List<String> deliverables;
}

/// A project with its plan: outcome, deliverables, tasks and milestones.
class ProjectDetail {
  const ProjectDetail({
    required this.id,
    required this.name,
    required this.health,
    required this.me,
    required this.people,
    this.version = 1,
    this.mode = 'Simple',
    this.outcome = '',
    this.brief = '',
    this.acceptOwner = '',
    this.start,
    this.closed = false,
    this.closedAt,
    this.migrated = false,
    this.lesson = '',
    this.canManage = false,
    this.deliverables = const [],
    this.tasks = const [],
    this.milestones = const [],
    this.activity = const [],
    this.controls = const ProjectControls(),
  });

  final String id, name, mode, outcome, brief, acceptOwner;
  final ProjectHealth health;

  /// My person id, and every person's name by id.
  final String me;
  final Map<String, String> people;

  /// The plan version the next save is based on.
  final int version;
  final DateTime? start, closedAt;
  final bool closed, migrated;

  /// The lesson recorded when the project closed.
  final String lesson;

  /// I own the project or run the workspace.
  final bool canManage;
  final List<Deliverable> deliverables;
  final List<PlanTask> tasks;
  final List<PlanMilestone> milestones;
  final List<PlanEntry> activity;
  final ProjectControls controls;

  bool get simple => mode == 'Simple';
  bool get advanced => mode == 'Advanced';

  String nameOf(String id) => people[id] ?? id;

  Iterable<PlanTask> tasksOf(Deliverable d) =>
      tasks.where((t) => t.deliverable == d.id);

  ProjectDetail copyWith({
    Map<String, String>? people,
    int? version,
    String? mode,
    ProjectControls? controls,
    bool? closed,
    DateTime? Function()? closedAt,
    String? lesson,
    List<Deliverable>? deliverables,
    List<PlanTask>? tasks,
    List<PlanMilestone>? milestones,
    List<PlanEntry>? activity,
  }) => ProjectDetail(
    id: id,
    name: name,
    health: health,
    me: me,
    people: people ?? this.people,
    version: version ?? this.version,
    mode: mode ?? this.mode,
    outcome: outcome,
    brief: brief,
    acceptOwner: acceptOwner,
    start: start,
    closed: closed ?? this.closed,
    closedAt: closedAt == null ? this.closedAt : closedAt(),
    migrated: migrated,
    lesson: lesson ?? this.lesson,
    canManage: canManage,
    deliverables: deliverables ?? this.deliverables,
    tasks: tasks ?? this.tasks,
    milestones: milestones ?? this.milestones,
    activity: activity ?? this.activity,
    controls: controls ?? this.controls,
  );
}

/// [days] working days after [from], skipping weekends.
DateTime addWorkingDays(DateTime from, int days) {
  var day = DateTime(from.year, from.month, from.day);
  while (day.weekday >= DateTime.saturday) {
    day = day.add(const Duration(days: 1));
  }
  for (var left = days; left > 0;) {
    day = day.add(const Duration(days: 1));
    if (day.weekday < DateTime.saturday) left--;
  }
  return day;
}

/// Working days from [from] to [to]; 0 when [to] isn't later.
int workingDaysBetween(DateTime from, DateTime to) {
  var day = DateTime(from.year, from.month, from.day);
  final end = DateTime(to.year, to.month, to.day);
  var count = 0;
  while (day.isBefore(end)) {
    day = day.add(const Duration(days: 1));
    if (day.weekday < DateTime.saturday) count++;
  }
  return count;
}
