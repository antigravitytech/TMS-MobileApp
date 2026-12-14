part of 'tasks_repository.dart';

final taskEditsRepositoryProvider = Provider<TaskEditsRepository>((ref) {
  final tasks = ref.watch(tasksRepositoryProvider);
  return tasks is LiveTasksRepository
      ? LiveTaskEditsRepository(tasks)
      : const MockTaskEditsRepository();
});

/// Changes to one task after it's created, as on the web's task drawer:
/// editing, the target date, closing and reopening, copying and deleting,
/// the checklist, comment likes and removals, and attachment removals.
abstract interface class TaskEditsRepository {
  /// The checklist and watchers, with the task as the server has it now.
  Future<TaskDetail> detail(TaskItem task);

  Future<TaskItem> update(
    TaskItem task, {
    String? title,
    String? description,
    TaskPriority? priority,
  });

  /// Public, or confidential and seen also by [viewers] (user ids).
  Future<TaskItem> setVisibility(
    TaskItem task, {
    required bool confidential,
    List<String> viewers = const [],
  });

  /// Moves the target date; the server requires a [reason].
  Future<TaskItem> changeDue(TaskItem task, DateTime due, String reason);

  /// Stops a task before approval. [reason] may be blank.
  Future<TaskItem> close(TaskItem task, String reason);

  /// Sends a completed or closed task back to work. [reason] may be blank.
  Future<TaskItem> reopen(TaskItem task, String reason);

  /// A copy of the task's core fields and checklist.
  Future<TaskItem> duplicate(TaskItem task);
  Future<void> delete(TaskItem task);

  Future<TaskChecklistItem> addChecklistItem(
    TaskItem task,
    String text,
    int position,
  );
  Future<void> setChecklistItem(TaskItem task, TaskChecklistItem item);
  Future<void> deleteChecklistItem(TaskItem task, TaskChecklistItem item);

  Future<void> toggleLike(TaskItem task, TaskComment comment);
  Future<void> deleteComment(TaskItem task, TaskComment comment);
  Future<void> deleteFile(TaskItem task, TaskFile file);

  /// Asks the people on a confidential task to let me see it.
  Future<void> requestAccess(String taskId);
}
