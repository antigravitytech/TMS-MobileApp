import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../authentication/application/account_session.dart';
import '../../authentication/domain/account.dart';
import '../../files/application/files_controller.dart';
import '../data/tasks_repository.dart';
import '../domain/task.dart';

/// One list tab's tasks and every tab's count. Network requests already
/// retry, so failures show at once.
final tasksListProvider = AsyncNotifierProvider.autoDispose
    .family<TasksList, TaskList, TaskScope>(
      TasksList.new,
      retry: (_, _) => null,
    );

/// One tab's tasks, a page at a time. Scrolling to the end loads the next
/// page and appends it.
class TasksList extends AsyncNotifier<TaskList> {
  TasksList(this.scope);
  final TaskScope scope;
  bool _loading = false, _refreshing = false;

  /// Whether the next page is on its way.
  bool get loadingMore => _loading;

  @override
  Future<TaskList> build() {
    _loading = false;
    return guardSession(
      ref,
      () => ref.watch(tasksRepositoryProvider).list(scope),
    );
  }

  /// Revalidates every loaded page before replacing the visible list.
  Future<void> refresh() async {
    if (state.isLoading || _loading || _refreshing) return;
    final current = state.value;
    if (current == null) {
      ref.invalidateSelf();
      return;
    }
    _refreshing = true;
    try {
      final repository = ref.read(tasksRepositoryProvider);
      final updated = await guardSession(ref, () async {
        var list = await repository.list(scope);
        for (var page = 2; page <= current.page && list.hasMore; page++) {
          list = list.append(await repository.list(scope, page: page));
        }
        return list;
      });
      if (ref.mounted && !_loading && identical(state.value, current)) {
        state = AsyncData(updated);
      }
    } on AccountFailure {
      // Keep the displayed pages when background refresh fails.
    } finally {
      _refreshing = false;
    }
  }

  /// Loads the next page, if there is one. Returns false when it failed;
  /// the list stays as it was so the next scroll can try again.
  Future<bool> loadMore() async {
    final current = state.value;
    if (current == null || !current.hasMore || _loading) return true;
    _loading = true;
    try {
      final next = await guardSession(
        ref,
        () => ref
            .read(tasksRepositoryProvider)
            .list(scope, page: current.page + 1),
      );
      if (ref.mounted && identical(state.value, current)) {
        state = AsyncData(current.append(next));
      }
      return true;
    } catch (_) {
      return false;
    } finally {
      _loading = false;
    }
  }
}

/// What the reviewer asked to change on a returned task, by task id.
final taskReturnNoteProvider = FutureProvider.autoDispose
    .family<String, TaskItem>(
      (ref, task) => guardSession(
        ref,
        () => ref.read(tasksRepositoryProvider).returnNote(task),
      ),
      retry: (_, _) => null,
    );

/// A status another screen asked My tasks to show, such as "Returned to
/// me". The Tasks tab applies it once and clears it.
final taskStatusRequestProvider =
    NotifierProvider<TaskStatusRequest, TaskStatus?>(TaskStatusRequest.new);

class TaskStatusRequest extends Notifier<TaskStatus?> {
  @override
  TaskStatus? build() => null;
  void show(TaskStatus status) => state = status;
  void clear() => state = null;
}

/// The task on the detail screen: the tapped task, passed along so opening
/// it needs no request. Actions replace it with the server's copy.
final openedTaskProvider = NotifierProvider<OpenedTask, TaskItem?>(
  OpenedTask.new,
);

class OpenedTask extends Notifier<TaskItem?> {
  @override
  TaskItem? build() => ref.watch(tasksRepositoryProvider).opened;

  TasksRepository get _repository => ref.read(tasksRepositoryProvider);

  void open(TaskItem task) => state = task;

  Future<void> start() => _act((task) => _repository.start(task));
  Future<void> submit(String note) =>
      _act((task) => _repository.submit(task, note));
  Future<void> complete() => _act((task) => _repository.complete(task));

  TaskEditsRepository get _edits => ref.read(taskEditsRepositoryProvider);

  /// Saves a new title, description or priority.
  Future<void> edit({
    String? title,
    String? description,
    TaskPriority? priority,
  }) => _act(
    (task) => _edits.update(
      task,
      title: title,
      description: description,
      priority: priority,
    ),
  );

  Future<void> setVisibility({
    required bool confidential,
    List<String> viewers = const [],
  }) async {
    await _act(
      (task) => _edits.setVisibility(
        task,
        confidential: confidential,
        viewers: viewers,
      ),
    );
  }

  Future<void> changeDue(DateTime due, String reason) =>
      _act((task) => _edits.changeDue(task, due, reason));
  Future<void> close(String reason) =>
      _act((task) => _edits.close(task, reason));
  Future<void> reopen(String reason) =>
      _act((task) => _edits.reopen(task, reason));

  /// Copies the task and opens the copy.
  Future<TaskItem?> duplicate() async {
    final task = state;
    if (task == null) return null;
    final copy = await guardSession(ref, () => _edits.duplicate(task));
    if (!ref.mounted) return copy;
    state = copy;
    ref.invalidate(tasksListProvider);
    return copy;
  }

  /// Deletes the task; the screen closes it afterwards.
  Future<void> delete() async {
    final task = state;
    if (task == null) return;
    await guardSession(ref, () => _edits.delete(task));
    if (ref.mounted) ref.invalidate(tasksListProvider);
  }

  Future<void> _act(Future<TaskItem> Function(TaskItem) action) async {
    final task = state;
    if (task == null) return;
    final updated = await guardSession(ref, () => action(task));
    if (!ref.mounted) return;
    state = updated;
    ref.invalidate(tasksListProvider);
  }
}

/// The Activity and Files tabs, loaded the first time each is shown.
final taskActivityProvider = FutureProvider.autoDispose
    .family<List<TaskActivity>, TaskItem>(
      (ref, task) => guardSession(
        ref,
        () => ref.read(tasksRepositoryProvider).activity(task),
      ),
      retry: (_, _) => null,
    );

final taskFilesProvider = FutureProvider.autoDispose
    .family<List<TaskFile>, TaskItem>(
      (ref, task) => guardSession(
        ref,
        () => ref.read(tasksRepositoryProvider).files(task),
      ),
      retry: (_, _) => null,
    );

/// The Comments tab, with adding a comment.
final taskCommentsProvider = AsyncNotifierProvider.autoDispose
    .family<TaskComments, List<TaskComment>, TaskItem>(
      TaskComments.new,
      retry: (_, _) => null,
    );

class TaskComments extends AsyncNotifier<List<TaskComment>> {
  TaskComments(this.task);
  final TaskItem task;

  @override
  Future<List<TaskComment>> build() =>
      guardSession(ref, () => ref.read(tasksRepositoryProvider).comments(task));

  /// Posts [body]; [mentions] are the user ids tagged in it.
  Future<void> add(String body, {List<String> mentions = const []}) async {
    if (body.trim().isEmpty) return;
    final saved = await guardSession(
      ref,
      () => ref
          .read(tasksRepositoryProvider)
          .comment(task, body, mentions: mentions),
    );
    if (ref.mounted) state = AsyncData([...?state.value, saved]);
  }

  TaskEditsRepository get _edits => ref.read(taskEditsRepositoryProvider);

  /// Likes or unlikes [comment] at once, and puts it back if that fails.
  Future<void> toggleLike(TaskComment comment) async {
    _replace(comment, comment.toggledLike());
    try {
      await guardSession(ref, () => _edits.toggleLike(task, comment));
    } catch (_) {
      if (ref.mounted) _replace(comment.toggledLike(), comment);
      rethrow;
    }
  }

  Future<void> remove(TaskComment comment) async {
    await guardSession(ref, () => _edits.deleteComment(task, comment));
    if (ref.mounted) {
      state = AsyncData([
        for (final c in state.value ?? const <TaskComment>[])
          if (c.id != comment.id) c,
      ]);
    }
  }

  void _replace(TaskComment old, TaskComment next) => state = AsyncData([
    for (final c in state.value ?? const <TaskComment>[])
      c.id == old.id ? next : c,
  ]);
}

/// People, projects and teams for New task, kept for the session.
final taskOptionsProvider = FutureProvider<TaskOptions>(
  (ref) =>
      guardSession(ref, () => ref.watch(tasksRepositoryProvider).options()),
  retry: (_, _) => null,
);

/// Creates a task and opens it without another request.
final createTaskProvider = Provider<Future<TaskItem> Function(TaskDraft)>(
  (ref) => (draft) async {
    final created = await guardSession(
      ref,
      () => ref.read(tasksRepositoryProvider).create(draft),
    );
    ref.read(openedTaskProvider.notifier).open(created);
    ref.invalidate(tasksListProvider);
    if (draft.attachments.isNotEmpty) ref.invalidate(filesProvider);
    return created;
  },
);
