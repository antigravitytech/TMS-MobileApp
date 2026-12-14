import 'task.dart';

/// One line of a task's checklist.
class TaskChecklistItem {
  const TaskChecklistItem({
    required this.id,
    required this.text,
    this.done = false,
    this.position = 0,
  });

  final String id, text;
  final bool done;
  final int position;

  TaskChecklistItem toggled() =>
      TaskChecklistItem(id: id, text: text, done: !done, position: position);
}

/// What `get-task` adds to a listed task: its checklist and watchers.
class TaskDetail {
  const TaskDetail({
    required this.task,
    this.checklist = const [],
    this.watchers = const [],
    this.visibleTo = const [],
  });

  final TaskItem task;
  final List<TaskChecklistItem> checklist;
  final List<TaskPerson> watchers;

  /// Who else may see a confidential task, beyond its assignee, assigner
  /// and approver.
  final List<TaskPerson> visibleTo;

  int get checked => checklist.where((c) => c.done).length;

  TaskDetail withChecklist(List<TaskChecklistItem> items) => TaskDetail(
    task: task,
    checklist: items,
    watchers: watchers,
    visibleTo: visibleTo,
  );
}
