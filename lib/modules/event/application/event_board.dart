import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_response.dart';
import '../../../shared/widgets/tms_member_picker.dart' show TmsMember;
import '../../authentication/application/account_session.dart';
import '../../authentication/domain/account.dart';
import '../../home/application/live_home.dart';
import '../../workspace/domain/local_workspace.dart';
import '../../workspace/domain/workspace_kind.dart';
import '../data/event_board_repository.dart';

enum EventBoardError implements Exception {
  /// A to-do without a title.
  todo,
  notice,
  changed,
}

typedef EventBoardState = ({LocalWorkspace space, bool saving});

/// Active workspace members, for picking who does a to-do.
final eventMembersProvider = FutureProvider.autoDispose
    .family<List<TmsMember>, String>(
      (ref, workspaceId) => guardSession(
        ref,
        () => ref.read(eventBoardRepositoryProvider).members(workspaceId),
      ),
      retry: (_, _) => null,
    );

final eventBoardProvider = AsyncNotifierProvider.autoDispose
    .family<EventBoard, EventBoardState, String>(
      EventBoard.new,
      retry: (_, _) => null,
    );

/// The live event checklist (`prep`) and notices.
class EventBoard extends AsyncNotifier<EventBoardState> {
  EventBoard(this.workspaceId);

  final String workspaceId;

  @override
  Future<EventBoardState> build() async {
    ref.watch(accountSessionProvider.select((account) => account?.id));
    final repo = ref.watch(eventBoardRepositoryProvider);
    final space = await guardSession(ref, () => repo.load(workspaceId));
    return (space: space, saving: false);
  }

  /// Adds a to-do, optionally assigned to [owner] (a user id).
  Future<void> addTodo(
    String input, {
    String? owner,
    DateTime? due,
    String note = '',
  }) async {
    final title = input.trim();
    if (title.isEmpty) throw EventBoardError.todo;
    final todo = (title: title, owner: owner, due: due, note: note.trim());
    await _write((repo) => repo.addTodo(workspaceId, todo));
  }

  Future<void> setTodoStage(WorkspaceRecord todo, int stage) =>
      _withLatest((repo, latest) {
        if (stage < 0 || stage >= eventChecklistStatuses.length) {
          throw EventBoardError.changed;
        }
        _row(latest, todo);
        return repo.setTodoStage(workspaceId, todo.id, stage);
      });

  Future<void> removeTodo(WorkspaceRecord todo) => _withLatest((repo, latest) {
    _row(latest, todo);
    return repo.removeTodo(workspaceId, todo.id);
  });

  Future<void> postNotice(String input) async {
    final text = input.trim();
    if (text.isEmpty) throw EventBoardError.notice;
    await _write((repo) => repo.postNotice(workspaceId, text));
  }

  Future<void> removeNotice(WorkspaceRecord notice) =>
      _withLatest((repo, latest) {
        _row(latest, notice);
        return repo.removeNotice(workspaceId, notice.id);
      });

  void _row(LocalWorkspace latest, WorkspaceRecord quote) {
    final row = latest
        .items(quote.section)
        .where((r) => r.id == quote.id)
        .firstOrNull;
    if (row == null || row.title != quote.title) {
      throw EventBoardError.changed;
    }
  }

  /// Reloads, then runs [action] against the latest space; a failure
  /// refreshes the board so the user sees what changed.
  Future<void> _withLatest(
    Future<LocalWorkspace> Function(EventBoardRepository, LocalWorkspace)
    action,
  ) => _write((repo) async {
    final latest = await guardSession(ref, () => repo.load(workspaceId));
    if (!ref.mounted ||
        ref.read(activeLiveWorkspaceProvider)?.id != workspaceId) {
      throw const AccountFailure(NetworkFailureType.forbidden);
    }
    return action(repo, latest);
  }, reconcileOnFailure: true);

  Future<void> _write(
    Future<LocalWorkspace> Function(EventBoardRepository) action, {
    bool reconcileOnFailure = false,
  }) async {
    final current = state.asData?.value;
    if (current == null || state.isLoading || current.saving) {
      throw const AccountFailure(NetworkFailureType.conflict);
    }
    final active = ref.read(activeLiveWorkspaceProvider);
    if (active == null ||
        active.id != workspaceId ||
        active.subtype != WorkspaceKind.event.name) {
      throw const AccountFailure(NetworkFailureType.forbidden);
    }

    final repo = ref.read(eventBoardRepositoryProvider);
    final keepAlive = ref.keepAlive();
    state = AsyncData((space: current.space, saving: true));
    bool stillActive() =>
        ref.mounted && ref.read(activeLiveWorkspaceProvider) == active;
    try {
      final result = await guardSession(ref, () => action(repo));
      if (stillActive()) state = AsyncData((space: result, saving: false));
    } on Exception {
      if (reconcileOnFailure && stillActive()) {
        final refreshed = await AsyncValue.guard(
          () => guardSession(ref, () => repo.load(workspaceId)),
        );
        if (stillActive()) {
          state = refreshed.whenData((space) => (space: space, saving: false));
        }
      }
      rethrow;
    } finally {
      if (ref.mounted &&
          state.value?.saving == true &&
          identical(state.value?.space, current.space)) {
        state = AsyncData(current);
      }
      keepAlive.close();
    }
  }
}
