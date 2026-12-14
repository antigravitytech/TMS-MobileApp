part of 'teams_repository.dart';

/// Managing a team, as the web's team settings do. Only live teams can be
/// managed; the preview's teams keep their reference data.
final teamAdminRepositoryProvider = Provider<TeamAdminRepository>((ref) {
  final teams = ref.watch(teamsRepositoryProvider);
  return teams is LiveTeamsRepository
      ? LiveTeamAdmin(teams._network)
      : const MockTeamAdmin();
});

abstract interface class TeamAdminRepository {
  /// Renames the team and sets or clears its description.
  Future<void> update(
    String teamId, {
    required String name,
    required String description,
  });

  /// Deletes the team; its projects stay, without a team.
  Future<void> delete(String teamId);

  /// Makes [userId] the lead, adding them when they aren't a member.
  Future<void> setLead(String teamId, String userId);
  Future<void> addMember(String teamId, String userId);
  Future<void> removeMember(String teamId, String membershipId);
  Future<void> createLane(String teamId, String name);
}
