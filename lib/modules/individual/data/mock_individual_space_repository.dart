part of 'individual_space_repository.dart';

/// Reads and writes the on-device workspace store, which holds the
/// reference records in mock mode.
class MockIndividualSpaceRepository implements IndividualSpaceRepository {
  const MockIndividualSpaceRepository(this._store, this._directory);

  final LocalWorkspaces _store;
  final Future<WorkspaceDirectory> Function() _directory;

  Future<LocalWorkspace> _current(String id) async {
    final directory = await _directory();
    final space = directory.workspaces.where((w) => w.id == id).firstOrNull;
    if (space == null) throw StateError('Unknown workspace $id');
    return space;
  }

  @override
  Future<LocalWorkspace> load(String workspaceId) => _current(workspaceId);

  @override
  Future<LocalWorkspace> add(String workspaceId, WorkspaceRecord record) async {
    await _store.saveRecord(workspaceId, record);
    return _current(workspaceId);
  }

  @override
  Future<LocalWorkspace> setStatus(
    String workspaceId,
    WorkspaceRecord record,
    WorkspaceStatus status,
  ) async {
    await _store.updateRecord(
      workspaceId,
      record.id,
      (r) => r.copyWith(status: status),
    );
    return _current(workspaceId);
  }

  @override
  Future<LocalWorkspace> pay(
    String workspaceId,
    WorkspaceRecord record,
    int amount,
  ) async {
    await _store.recordPayment(workspaceId, record.id, amount);
    return _current(workspaceId);
  }

  @override
  Future<LocalWorkspace> remove(
    String workspaceId,
    WorkspaceRecord record,
  ) async {
    await _store.removeRecord(workspaceId, record.id);
    return _current(workspaceId);
  }
}
