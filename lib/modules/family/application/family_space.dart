import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/environment.dart';
import '../../authentication/application/account_session.dart';
import '../../workspace/application/local_workspaces.dart';
import '../../workspace/application/workspace_writer.dart';
import '../../workspace/domain/local_workspace.dart';
import '../../workspace/domain/workspace_kind.dart';
import '../data/family_space_repository.dart';

export '../data/family_space_repository.dart' show FamilyHub, familyFirstName;

/// One Family workspace's hub: household, errands, gate visitor, rewards
/// and points. Loads once; each action replaces it with the server's copy.
/// Writes run one after another.
final familySpaceProvider = AsyncNotifierProvider.autoDispose
    .family<FamilySpace, FamilyHub, String>(
      FamilySpace.new,
      retry: (_, _) => null,
    );

class FamilySpace extends AsyncNotifier<FamilyHub> implements WorkspaceWriter {
  FamilySpace(this.workspaceId);
  final String workspaceId;
  Future<void> _pending = Future.value();

  FamilySpaceRepository get _repository =>
      ref.read(familySpaceRepositoryProvider);

  @override
  Future<FamilyHub> build() {
    if (!ref.watch(environmentProvider).isLive) {
      ref.watch(localWorkspacesProvider);
    }
    return guardSession(
      ref,
      () => ref.watch(familySpaceRepositoryProvider).load(workspaceId),
    );
  }

  Future<void> _write(Future<FamilyHub> Function(FamilySpaceRepository) act) {
    final result = _pending.then((_) async {
      await future;
      if (!ref.mounted) return;
      final hub = await guardSession(ref, () => act(_repository));
      if (ref.mounted) state = AsyncData(hub);
    });
    _pending = result.then<void>((_) {}, onError: (Object _, StackTrace _) {});
    return result;
  }

  Future<void> addErrand({
    required String who,
    required String title,
    int issued = 0,
  }) => _write(
    (r) => r.addErrand(workspaceId, who: who, title: title, issued: issued),
  );

  Future<void> changeReceived(WorkspaceRecord errand) =>
      _write((r) => r.changeReceived(workspaceId, errand));

  Future<void> addReward(String name, int cost) =>
      _write((r) => r.addReward(workspaceId, name, cost));

  Future<void> redeem(WorkspaceRecord reward, WorkspaceRecord person) =>
      _write((r) => r.redeem(workspaceId, reward, person));

  Future<void> award(WorkspaceRecord person, int points) =>
      _write((r) => r.award(workspaceId, person, points));

  Future<void> logVisitor(String name) =>
      _write((r) => r.logVisitor(workspaceId, name));

  Future<void> decideVisitor(WorkspaceRecord visitor, {required bool allow}) =>
      _write((r) => r.decideVisitor(workspaceId, visitor, allow: allow));

  /// A household member by first name.
  WorkspaceRecord? person(String firstName) => state.value?.space
      .items(WorkspaceSection.household)
      .where((p) => familyFirstName(p) == firstName)
      .firstOrNull;

  WorkspaceRecord _find(String id) =>
      state.value?.space.records.where((r) => r.id == id).firstOrNull ??
      (throw const WorkspaceChangeUnavailable());

  // WorkspaceWriter, for the generic Errands and Visitors lists ----------

  @override
  Future<void> saveRecord(
    String workspaceId,
    WorkspaceRecord record, {
    Iterable<String> alsoAssignTo = const [],
  }) async {
    if (record.id.isNotEmpty) throw const WorkspaceChangeUnavailable();
    return switch (record.section) {
      WorkspaceSection.errands => addErrand(
        who: record.person,
        title: record.title,
        issued: record.amount,
      ),
      WorkspaceSection.rewards => addReward(record.title, record.points),
      WorkspaceSection.visitors => logVisitor(record.title),
      _ => throw const WorkspaceChangeUnavailable(),
    };
  }

  /// Only "change received" and a visitor decision reach the server.
  @override
  Future<void> updateRecord(
    String workspaceId,
    String recordId,
    WorkspaceRecord Function(WorkspaceRecord) change,
  ) async {
    final current = _find(recordId);
    final next = change(current);
    if (current.section == WorkspaceSection.errands &&
        next.flagged &&
        !current.flagged) {
      return changeReceived(current);
    }
    if (current.section == WorkspaceSection.visitors &&
        next.status != current.status &&
        (next.status == WorkspaceStatus.confirmed ||
            next.status == WorkspaceStatus.declined)) {
      return decideVisitor(
        current,
        allow: next.status == WorkspaceStatus.confirmed,
      );
    }
    throw const WorkspaceChangeUnavailable();
  }

  @override
  Future<void> recordPayment(
    String workspaceId,
    String recordId,
    int amount,
  ) async => throw const WorkspaceChangeUnavailable();

  @override
  Future<void> removeRecord(String workspaceId, String recordId) async =>
      throw const WorkspaceChangeUnavailable();
}
