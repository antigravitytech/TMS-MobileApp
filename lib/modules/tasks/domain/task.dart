export 'task_draft.dart';

/// Task workflow states, in order, with their API codes.
enum TaskStatus {
  notStarted('not_started'),
  inProgress('in_progress'),
  submitted('submitted'),
  returned('returned'),
  completed('completed'),

  /// Stopped by the person who assigned it; no more work is needed.
  closed('closed');

  const TaskStatus(this.code);
  final String code;
  static TaskStatus parse(String code) =>
      values.firstWhere((s) => s.code == code, orElse: () => notStarted);
}

/// Lowest to highest; the API calls the top one `critical`.
enum TaskPriority {
  low('low'),
  medium('medium'),
  high('high'),
  critical('critical');

  const TaskPriority(this.code);
  final String code;
  static TaskPriority parse(String code) =>
      values.firstWhere((p) => p.code == code, orElse: () => medium);
}

enum TaskType {
  standalone('standalone'),
  project('project'),
  team('team'),
  recurring('recurring');

  const TaskType(this.code);
  final String code;
  static TaskType parse(String code) =>
      values.firstWhere((t) => t.code == code, orElse: () => standalone);
}

/// The list tabs: tasks assigned to me, ones I asked for, my teams', all.
enum TaskScope { mine, requests, team, all }

class TaskPerson {
  const TaskPerson(this.id, this.name, {this.photo});
  final String id, name;

  /// Their profile photo, when they have one.
  final String? photo;
  String get firstName => name.split(' ').first;
}

/// What the signed-in user may do to a task right now.
class TaskPermissions {
  const TaskPermissions({
    this.canStart = false,
    this.canSubmit = false,
    this.canComplete = false,
    this.canComment = true,
    this.canUpload = true,
    this.canEdit = false,
    this.canDelete = false,
    this.canChangeDue = false,
    this.canClose = false,
    this.canToggleChecklist = true,
  });
  final bool canStart, canSubmit, canComplete, canComment, canUpload;

  /// Editing fields, duplicating and reopening; deleting it; moving the
  /// target date; closing it (the assigner, before it's approved); ticking
  /// the checklist.
  final bool canEdit, canDelete, canChangeDue, canClose, canToggleChecklist;
}

class TaskItem {
  const TaskItem({
    required this.id,
    required this.reference,
    required this.title,
    required this.status,
    required this.priority,
    required this.type,
    this.description = '',
    this.project = '',
    this.confidential = false,
    this.assignee,
    this.assigner,
    this.approver,
    this.due,
    this.originalDue,
    this.completedAt,
    this.createdAt,
    this.submittedAt,
    this.round = 0,
    this.fileCount = 0,
    this.scopes = const {TaskScope.all},
    this.permissions = const TaskPermissions(),
  });

  final String id;

  /// The workspace's short code, like `TK-142`.
  final String reference;
  final String title, description;
  final TaskStatus status;
  final TaskPriority priority;
  final TaskType type;

  /// The project or team the task belongs to; empty when standalone.
  final String project;
  final bool confidential;
  final TaskPerson? assignee, assigner, approver;
  final DateTime? due, originalDue, completedAt, createdAt, submittedAt;

  /// How many times it has been submitted, and how many files it has.
  final int round, fileCount;

  /// Which list tabs show it.
  final Set<TaskScope> scopes;
  final TaskPermissions permissions;

  bool get done => status == TaskStatus.completed;

  /// Approved, completed or closed: no more work happens on it.
  bool get finished => done || status == TaskStatus.closed;

  /// Whole days past due, or 0.
  int overdueDays(DateTime today) {
    final due = this.due;
    if (due == null || finished) return 0;
    final days = DateTime(
      today.year,
      today.month,
      today.day,
    ).difference(DateTime(due.year, due.month, due.day)).inDays;
    return days > 0 ? days : 0;
  }

  /// This task with edited fields, keeping its workflow state.
  TaskItem edited({
    String? title,
    String? description,
    TaskPriority? priority,
    DateTime? due,
  }) => TaskItem(
    id: id,
    reference: reference,
    title: title ?? this.title,
    status: status,
    priority: priority ?? this.priority,
    type: type,
    description: description ?? this.description,
    project: project,
    confidential: confidential,
    assignee: assignee,
    assigner: assigner,
    approver: approver,
    due: due ?? this.due,
    originalDue: originalDue,
    completedAt: completedAt,
    createdAt: createdAt,
    submittedAt: submittedAt,
    round: round,
    fileCount: fileCount,
    scopes: scopes,
    permissions: permissions,
  );

  TaskItem copyWith({TaskStatus? status, int? round}) => TaskItem(
    id: id,
    reference: reference,
    title: title,
    status: status ?? this.status,
    priority: priority,
    type: type,
    description: description,
    project: project,
    confidential: confidential,
    assignee: assignee,
    assigner: assigner,
    approver: approver,
    due: due,
    originalDue: originalDue,
    completedAt: status == TaskStatus.completed ? DateTime.now() : completedAt,
    createdAt: createdAt,
    submittedAt: status == TaskStatus.submitted ? DateTime.now() : submittedAt,
    round: round ?? this.round,
    fileCount: fileCount,
    scopes: scopes,
    permissions: TaskPermissions(
      canStart: (status ?? this.status) == TaskStatus.notStarted,
      canSubmit: const {
        TaskStatus.inProgress,
        TaskStatus.returned,
      }.contains(status ?? this.status),
      canComment: permissions.canComment,
      canUpload: permissions.canUpload,
      canEdit: permissions.canEdit,
      canDelete: permissions.canDelete,
      canChangeDue: permissions.canChangeDue,
      canClose: permissions.canClose,
      canToggleChecklist: permissions.canToggleChecklist,
    ),
  );
}

/// A comment, an activity entry or an attached file on a task.
class TaskComment {
  const TaskComment(
    this.author,
    this.body,
    this.at, {
    this.mine = false,
    this.id = '',
    this.likes = 0,
    this.liked = false,
  });
  final TaskPerson author;
  final String body;
  final DateTime at;
  final bool mine;
  final String id;

  /// How many people liked it, and whether I'm one of them.
  final int likes;
  final bool liked;

  TaskComment toggledLike() => TaskComment(
    author,
    body,
    at,
    mine: mine,
    id: id,
    likes: (likes + (liked ? -1 : 1)).clamp(0, 1 << 30),
    liked: !liked,
  );
}

class TaskActivity {
  const TaskActivity(this.actor, this.kind, this.at, {this.note = ''});
  final TaskPerson? actor;

  /// The API's activity kind, such as `created`, `started` or `submitted`.
  final String kind;
  final DateTime at;
  final String note;
}

class TaskFile {
  const TaskFile(this.name, this.size, {this.id = '', this.mine = false});
  final String name;
  final int size;
  final String id;

  /// Whether I uploaded it.
  final bool mine;
}

/// A list tab's tasks with the count for every tab.
class TaskList {
  const TaskList(
    this.tasks,
    this.counts, {
    this.page = 1,
    this.hasMore = false,
  });
  final List<TaskItem> tasks;
  final Map<TaskScope, int> counts;

  /// The last page loaded, and whether the server has more after it.
  final int page;
  final bool hasMore;

  /// This list with [next] appended, skipping tasks already shown.
  TaskList append(TaskList next) {
    final seen = {for (final t in tasks) t.id};
    return TaskList(
      [...tasks, ...next.tasks.where((t) => !seen.contains(t.id))],
      counts,
      page: next.page,
      hasMore: next.hasMore,
    );
  }
}
