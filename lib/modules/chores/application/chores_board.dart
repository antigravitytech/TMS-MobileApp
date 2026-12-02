import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/environment.dart';
import '../../../core/services/shared_pref_service.dart';
import '../../authentication/application/account_session.dart';
import '../../workspace/application/local_workspaces.dart';
import '../../workspace/domain/local_workspace.dart';
import '../../workspace/domain/workspace_kind.dart';
import '../data/chores_repository.dart';
import '../domain/chores_board.dart';

/// What finishing or reopening a chore did, for the screen's feedback.
enum ChoreDone {
  /// Reopened; points already given aren't taken back.
  reopened,

  /// Done, with no points on it.
  done,

  /// Done, and its points were given.
  earned,

  /// Done; only a parent (owner or admin) can give the points.
  needsParent,

  /// Done; the person has no app account, so can't earn points.
  needsAccount,

  /// Done, but giving the points failed; [ChoresBoardController.award]
  /// retries.
  pointsFailed,

  /// Nothing saved.
  failed,
}

/// A family's chores, household and points. Loads once; each change
/// replaces the part the server returned. Writes run one after another.
final choresBoardProvider = AsyncNotifierProvider.autoDispose
    .family<ChoresBoardController, ChoresBoard, String>(
      ChoresBoardController.new,
      retry: (_, _) => null,
    );

class ChoresBoardController extends AsyncNotifier<ChoresBoard> {
  ChoresBoardController(this.workspaceId);
  final String workspaceId;
  Future<void> _pending = Future.value();

  ChoresRepository get _repository => ref.read(choresRepositoryProvider);
  String get _awardedKey => 'chores.awarded.$workspaceId';

  @override
  Future<ChoresBoard> build() {
    if (!ref.watch(environmentProvider).isLive) {
      ref.watch(localWorkspacesProvider);
    }
    return guardSession(
      ref,
      () => ref.watch(choresRepositoryProvider).load(workspaceId),
    );
  }

  Future<T> _write<T>(Future<T> Function() action) {
    final result = _pending.then((_) async {
      await future;
      return guardSession(ref, action);
    });
    _pending = result.then<void>((_) {}, onError: (Object _, StackTrace _) {});
    return result;
  }

  void _chores(List<WorkspaceRecord> chores) {
    final board = state.value;
    if (ref.mounted && board != null) {
      state = AsyncData(board.copyWith(chores: chores));
    }
  }

  Future<void> add(NewChore chore) async =>
      _chores(await _write(() => _repository.add(workspaceId, chore)));

  /// Starts a chore, or puts a started one back to do.
  Future<bool> toggleStarted(WorkspaceRecord chore) async {
    try {
      _chores(
        await _write(
          () => _repository.setStatus(
            workspaceId,
            chore,
            chore.status == WorkspaceStatus.inProgress
                ? WorkspaceStatus.todo
                : WorkspaceStatus.inProgress,
          ),
        ),
      );
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Ticks or unticks a chore. Ticking awards its points once, to an app
  /// user, when a parent ticks it.
  Future<ChoreDone> toggleDone(WorkspaceRecord chore) async {
    final done = chore.status != WorkspaceStatus.done;
    try {
      _chores(
        await _write(
          () => _repository.setStatus(
            workspaceId,
            chore,
            done ? WorkspaceStatus.done : WorkspaceStatus.todo,
          ),
        ),
      );
    } catch (_) {
      return ChoreDone.failed;
    }
    if (!done) return ChoreDone.reopened;
    return award(chore);
  }

  /// Gives a done chore's points, once. Also retries a failed award.
  Future<ChoreDone> award(WorkspaceRecord chore) async {
    if (chore.points <= 0) return ChoreDone.done;
    if (_repository.pointsFromStatus) return ChoreDone.earned;
    final board = state.value;
    final person = board?.person(chore.person);
    if (board == null || person == null || person.userId == null) {
      return ChoreDone.needsAccount;
    }
    if (!board.canAward) return ChoreDone.needsParent;
    final awarded =
        SharedPreferencesService.getStringList(key: _awardedKey) ?? const [];
    if (awarded.contains(chore.id)) return ChoreDone.earned;
    try {
      final points = await _write(
        () => _repository.award(workspaceId, person, chore.points),
      );
      await SharedPreferencesService.setStringList(
        key: _awardedKey,
        value: [...awarded, chore.id],
      );
      final current = state.value;
      if (ref.mounted && current != null) {
        state = AsyncData(current.copyWith(points: points));
      }
      return ChoreDone.earned;
    } catch (_) {
      return ChoreDone.pointsFailed;
    }
  }
}
