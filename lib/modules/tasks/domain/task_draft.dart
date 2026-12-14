import '../../files/domain/file_item.dart';
import 'task.dart';

/// Who and what a new task can be assigned to.
class TaskOptions {
  const TaskOptions({
    required this.me,
    required this.people,
    this.projects = const [],
    this.teams = const [],
  });
  final TaskPerson me;
  final List<TaskPerson> people;

  /// `(id, name)` pairs.
  final List<(String, String)> projects, teams;
}

class TaskDraft {
  const TaskDraft({
    required this.title,
    required this.description,
    required this.type,
    required this.assignee,
    required this.due,
    required this.priority,
    required this.confidential,
    this.coAssignees = const [],
    this.start,
    this.projectId,
    this.teamId,
    this.attachments = const [],
    this.imageIds = const [],
  });
  final String title, description;
  final TaskType type;
  final TaskPerson assignee;

  /// Others who each get their own copy of the task.
  final List<TaskPerson> coAssignees;
  final DateTime due;

  /// The server starts the task today when this is null.
  final DateTime? start;
  final TaskPriority priority;
  final bool confidential;
  final String? projectId, teamId;
  final List<PickedFile> attachments;

  /// Workspace files the description shows inline as `![name](url)`.
  final List<String> imageIds;

  List<TaskPerson> get assignees => [assignee, ...coAssignees];
}

/// Submitted work waiting for my review, with the review counters.
class ReviewQueue {
  const ReviewQueue({
    required this.tasks,
    required this.avgHours,
    required this.approved,
    required this.returned,
  });

  /// Oldest submission first.
  final List<TaskItem> tasks;
  final double avgHours;

  /// Approved and returned this week.
  final int approved, returned;

  /// After deciding [task]: it leaves the queue and a counter goes up.
  ReviewQueue decided(TaskItem task, {required bool approved}) => ReviewQueue(
    tasks: [
      for (final t in tasks)
        if (t.id != task.id) t,
    ],
    avgHours: avgHours,
    approved: this.approved + (approved ? 1 : 0),
    returned: returned + (approved ? 0 : 1),
  );
}
