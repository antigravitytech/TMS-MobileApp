part of 'tasks_repository.dart';

/// The local preview keeps edits on the opened task only; nothing is sent.
class MockTaskEditsRepository implements TaskEditsRepository {
  const MockTaskEditsRepository();

  static Future<T> _soon<T>(T value) =>
      Future.delayed(const Duration(milliseconds: 250), () => value);

  @override
  Future<TaskDetail> detail(TaskItem task) => _soon(TaskDetail(task: task));

  @override
  Future<TaskItem> update(
    TaskItem task, {
    String? title,
    String? description,
    TaskPriority? priority,
  }) => _soon(
    task.edited(title: title, description: description, priority: priority),
  );

  @override
  Future<TaskItem> setVisibility(
    TaskItem task, {
    required bool confidential,
    List<String> viewers = const [],
  }) => _soon(task);

  @override
  Future<TaskItem> changeDue(TaskItem task, DateTime due, String reason) =>
      _soon(task.edited(due: due));

  @override
  Future<TaskItem> close(TaskItem task, String reason) =>
      _soon(task.copyWith(status: TaskStatus.closed));

  @override
  Future<TaskItem> reopen(TaskItem task, String reason) =>
      _soon(task.copyWith(status: TaskStatus.inProgress));

  @override
  Future<TaskItem> duplicate(TaskItem task) => _soon(task);

  @override
  Future<void> delete(TaskItem task) => _soon(null);

  @override
  Future<TaskChecklistItem> addChecklistItem(
    TaskItem task,
    String text,
    int position,
  ) => _soon(
    TaskChecklistItem(
      id: 'local-${DateTime.now().microsecondsSinceEpoch}',
      text: text.trim(),
      position: position,
    ),
  );

  @override
  Future<void> setChecklistItem(TaskItem task, TaskChecklistItem item) =>
      _soon(null);

  @override
  Future<void> deleteChecklistItem(TaskItem task, TaskChecklistItem item) =>
      _soon(null);

  @override
  Future<void> toggleLike(TaskItem task, TaskComment comment) => _soon(null);

  @override
  Future<void> deleteComment(TaskItem task, TaskComment comment) => _soon(null);

  @override
  Future<void> deleteFile(TaskItem task, TaskFile file) => _soon(null);

  @override
  Future<void> requestAccess(String taskId) => _soon(null);
}
