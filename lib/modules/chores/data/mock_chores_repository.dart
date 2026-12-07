part of 'chores_repository.dart';

/// Chores in the on-device store. A done chore's points count straight
/// away, as in the prototype.
class MockChoresRepository implements ChoresRepository {
  const MockChoresRepository(this._store, this._directory);

  final LocalWorkspaces _store;
  final Future<WorkspaceDirectory> Function() _directory;

  static const _people = ['Tobi', 'Ada', 'Bisi', 'Kwame', 'Sule'];

  @override
  bool get pointsFromStatus => true;

  Future<LocalWorkspace?> _space(String id) async =>
      (await _directory()).workspaces.where((w) => w.id == id).firstOrNull;

  Future<List<WorkspaceRecord>> _chores(String id) async {
    final records =
        (await _space(id))
            ?.items(WorkspaceSection.chores)
            .where((r) => r.fields['ledger'] != 'true')
            .toList() ??
        const <WorkspaceRecord>[];
    final added = records.where((r) => !r.id.startsWith('family-ref-'));
    return [
      ...added.toList().reversed,
      ...records.where((r) => r.id.startsWith('family-ref-')),
    ];
  }

  @override
  Future<ChoresBoard> load(String workspaceId) async {
    final space = await _space(workspaceId);
    return ChoresBoard(
      chores: await _chores(workspaceId),
      people: [
        for (final name in _people)
          ChorePerson(
            name,
            kid: ChorePerson.previewKids.contains(name),
            earns: ChorePerson.previewKids.contains(name),
          ),
      ],
      points: {
        for (final name in _people) name: space?.availablePoints(name) ?? 0,
      },
    );
  }

  @override
  Future<List<WorkspaceRecord>> add(String workspaceId, NewChore chore) async {
    await _store.saveRecord(
      workspaceId,
      WorkspaceRecord(
        id: '',
        section: WorkspaceSection.chores,
        title: chore.title,
        notes: chore.note.trim(),
        person: chore.who.name,
        points: chore.points,
        date: chore.due,
        fields: {'dueKey': ?choreDueKey(chore.due, DateTime.now())},
      ),
    );
    return _chores(workspaceId);
  }

  @override
  Future<List<WorkspaceRecord>> setStatus(
    String workspaceId,
    WorkspaceRecord chore,
    WorkspaceStatus status,
  ) async {
    await _store.updateRecord(
      workspaceId,
      chore.id,
      (r) => r.copyWith(status: status),
    );
    return _chores(workspaceId);
  }

  @override
  Future<Map<String, int>> award(
    String workspaceId,
    ChorePerson person,
    int points,
  ) async => (await load(workspaceId)).points;
}
