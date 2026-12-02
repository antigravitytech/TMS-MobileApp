import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_response.dart';
import '../../authentication/application/account_session.dart';
import '../../authentication/domain/account.dart';
import '../../chores/application/chores_board.dart';
import '../../chores/data/chores_repository.dart';
import '../../home/application/live_home.dart';
import '../../school/application/school_controller.dart';
import '../../school/data/school_repository.dart';
import '../../workspace/domain/workspace_kind.dart';
import '../data/kid_home_data.dart';

typedef KidHomeScope = ({AccountWorkspace workspace, String userId});

final kidHomeActionsProvider = NotifierProvider.autoDispose
    .family<KidHomeActions, bool, KidHomeScope>(KidHomeActions.new);

class KidHomeActions extends Notifier<bool> {
  KidHomeActions(this.scope);
  final KidHomeScope scope;

  @override
  bool build() => false;

  String get _workspaceId => scope.workspace.id;

  Future<void> toggleChore(String id) async {
    if (state) return;
    final chore = _current().chores?.where((row) => row.id == id).firstOrNull;
    if (chore == null) throw const AccountFailure(NetworkFailureType.forbidden);
    await _write(() async {
      await ref
          .read(choresRepositoryProvider)
          .setStatus(
            _workspaceId,
            chore,
            chore.status == WorkspaceStatus.done
                ? WorkspaceStatus.todo
                : WorkspaceStatus.done,
          );
      if (ref.mounted) ref.invalidate(choresBoardProvider(_workspaceId));
    });
  }

  Future<void> finishSchool(String id) async {
    if (state) return;
    final item = _current().school?.where((row) => row.id == id).firstOrNull;
    if (item == null || item.done || !item.canMarkDone) {
      throw const AccountFailure(NetworkFailureType.forbidden);
    }
    await _write(() async {
      await ref
          .read(schoolRepositoryProvider)
          .setDone(_workspaceId, item, true);
      if (ref.mounted) ref.invalidate(schoolControllerProvider(_workspaceId));
    });
  }

  KidHomeData _current() {
    final dashboard = ref.read(liveHomeProvider(scope.workspace)).asData?.value;
    if (dashboard == null ||
        ref.read(accountSessionProvider)?.id != scope.userId ||
        ref.read(activeLiveWorkspaceProvider)?.id != _workspaceId ||
        familyHomeRole(dashboard.data) != FamilyHomeRole.child) {
      throw const AccountFailure(NetworkFailureType.forbidden);
    }
    return KidHomeData.fromDashboard(
      dashboard.data,
      dashboard.space,
      scope.userId,
    );
  }

  Future<void> _write(Future<void> Function() save) async {
    state = true;
    try {
      await guardSession(ref, save);
    } finally {
      if (ref.mounted &&
          ref.read(accountSessionProvider)?.id == scope.userId &&
          ref.read(activeLiveWorkspaceProvider)?.id == _workspaceId) {
        await ref
            .refresh(liveHomeProvider(scope.workspace).future)
            .then<void>((_) {}, onError: (Object _, StackTrace _) {});
      }
      if (ref.mounted) state = false;
    }
  }
}
