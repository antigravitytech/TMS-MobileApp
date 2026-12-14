part of 'teams_repository.dart';

/// The preview's teams can't be managed; the team page hides these actions.
class MockTeamAdmin implements TeamAdminRepository {
  const MockTeamAdmin();

  @override
  Future<void> update(
    String teamId, {
    required String name,
    required String description,
  }) async {}
  @override
  Future<void> delete(String teamId) async {}
  @override
  Future<void> setLead(String teamId, String userId) async {}
  @override
  Future<void> addMember(String teamId, String userId) async {}
  @override
  Future<void> removeMember(String teamId, String membershipId) async {}
  @override
  Future<void> createLane(String teamId, String name) async {}
}
