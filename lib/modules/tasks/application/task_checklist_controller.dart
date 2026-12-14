import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../authentication/application/account_session.dart';
import '../data/tasks_repository.dart';
import '../domain/task.dart';
import '../domain/task_detail.dart';
import 'tasks_controller.dart';

/// The open task's checklist and watchers, from `get-task`. Ticks show at
/// once and go back if the server refuses them.
final taskDetailProvider = AsyncNotifierProvider.autoDispose
    .family<TaskDetailNotifier, TaskDetail, TaskItem>(
      TaskDetailNotifier.new,
      retry: (_, _) => null,
    );

class TaskDetailNotifier extends AsyncNotifier<TaskDetail> {
  TaskDetailNotifier(this.task);
  final TaskItem task;

  TaskEditsRepository get _edits => ref.read(taskEditsRepositoryProvider);

  @override
  Future<TaskDetail> build() => guardSession(ref, () => _edits.detail(task));

  List<TaskChecklistItem> get _items =>
      state.value?.checklist ?? const <TaskChecklistItem>[];

  void _set(List<TaskChecklistItem> items) {
    final detail = state.value;
    if (detail != null) state = AsyncData(detail.withChecklist(items));
  }

  /// Adds [text] at the end of the list.
  Future<void> add(String text) async {
    if (text.trim().isEmpty) return;
    final item = await guardSession(
      ref,
      () => _edits.addChecklistItem(task, text, _items.length),
    );
    if (ref.mounted) _set([..._items, item]);
  }

  Future<void> toggle(TaskChecklistItem item) async {
    final before = _items;
    final next = item.toggled();
    _set([for (final c in before) c.id == item.id ? next : c]);
    try {
      await guardSession(ref, () => _edits.setChecklistItem(task, next));
    } catch (_) {
      if (ref.mounted) _set(before);
      rethrow;
    }
  }

  Future<void> remove(TaskChecklistItem item) async {
    final before = _items;
    _set([
      for (final c in before)
        if (c.id != item.id) c,
    ]);
    try {
      await guardSession(ref, () => _edits.deleteChecklistItem(task, item));
    } catch (_) {
      if (ref.mounted) _set(before);
      rethrow;
    }
  }
}

/// Removes an attachment, then reloads the Files tab.
final deleteTaskFileProvider = Provider(
  (ref) => (TaskItem task, TaskFile file) async {
    await guardSession(
      ref,
      () => ref.read(taskEditsRepositoryProvider).deleteFile(task, file),
    );
    ref.invalidate(taskFilesProvider(task));
  },
);

/// Asks for access to a confidential task the user can't open.
final requestTaskAccessProvider = Provider(
  (ref) =>
      (String taskId) => guardSession(
        ref,
        () => ref.read(taskEditsRepositoryProvider).requestAccess(taskId),
      ),
);
