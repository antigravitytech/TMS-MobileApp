part of 'family_space_repository.dart';

/// The reference family in the on-device store. Points come from done
/// chores and school work, less what's been spent.
class MockFamilySpaceRepository implements FamilySpaceRepository {
  const MockFamilySpaceRepository(this._store, this._directory);

  final LocalWorkspaces _store;
  final Future<WorkspaceDirectory> Function() _directory;

  @override
  Future<FamilyHub> load(String workspaceId) async => FamilyHub(
    (await _directory()).workspaces.firstWhere((w) => w.id == workspaceId),
  );

  Future<FamilyHub> _save(String id, WorkspaceRecord record) async {
    await _store.saveRecord(id, record);
    return load(id);
  }

  @override
  Future<FamilyHub> addErrand(
    String workspaceId, {
    required String who,
    required String title,
    int issued = 0,
  }) => _save(
    workspaceId,
    WorkspaceRecord(
      id: '',
      section: WorkspaceSection.errands,
      title: title,
      person: who,
      amount: issued,
      points: 0,
    ),
  );

  @override
  Future<FamilyHub> changeReceived(
    String workspaceId,
    WorkspaceRecord errand,
  ) async {
    await _store.updateRecord(
      workspaceId,
      errand.id,
      (r) => r.copyWith(
        flagged: true,
        status: WorkspaceStatus.done,
        fields: {...r.fields, 'changeReceived': 'true'},
      ),
    );
    return load(workspaceId);
  }

  @override
  Future<FamilyHub> addReward(String workspaceId, String name, int cost) =>
      _save(
        workspaceId,
        WorkspaceRecord(
          id: '',
          section: WorkspaceSection.rewards,
          title: name,
          points: cost,
        ),
      );

  @override
  Future<FamilyHub> redeem(
    String workspaceId,
    WorkspaceRecord reward,
    WorkspaceRecord person,
  ) async {
    await _store.redeemReward(workspaceId, reward.id, familyFirstName(person));
    return load(workspaceId);
  }

  /// The preview's points follow done work, so there's nothing to send.
  @override
  Future<FamilyHub> award(
    String workspaceId,
    WorkspaceRecord person,
    int points,
  ) => load(workspaceId);

  @override
  Future<FamilyHub> logVisitor(String workspaceId, String name) => _save(
    workspaceId,
    WorkspaceRecord(
      id: '',
      section: WorkspaceSection.visitors,
      title: name,
      date: DateTime.now(),
      status: WorkspaceStatus.pending,
      points: 0,
    ),
  );

  @override
  Future<FamilyHub> decideVisitor(
    String workspaceId,
    WorkspaceRecord visitor, {
    required bool allow,
  }) async {
    await _store.updateRecord(
      workspaceId,
      visitor.id,
      (r) => r.copyWith(
        status: allow ? WorkspaceStatus.confirmed : WorkspaceStatus.declined,
      ),
    );
    return load(workspaceId);
  }
}
