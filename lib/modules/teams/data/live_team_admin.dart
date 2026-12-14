part of 'teams_repository.dart';

/// [TeamAdminRepository] over the `/team` API.
class LiveTeamAdmin implements TeamAdminRepository {
  const LiveTeamAdmin(this._network);
  final NetworkCallsRepository _network;

  static String _e(String id) => Uri.encodeComponent(id);

  @override
  Future<void> update(
    String teamId, {
    required String name,
    required String description,
  }) async => accountPayload(
    await _network.put<Object>(
      '/team/update-team/${_e(teamId)}/',
      data: {
        'name': name.trim(),
        'description': description.trim().isEmpty ? null : description.trim(),
      },
    ),
  );

  @override
  Future<void> delete(String teamId) async => accountPayload(
    await _network.delete<Object>('/team/delete-team/${_e(teamId)}/'),
  );

  @override
  Future<void> setLead(String teamId, String userId) async => accountPayload(
    await _network.patch<Object>(
      '/team/set-lead/${_e(teamId)}/',
      data: {'user_id': userId},
    ),
  );

  @override
  Future<void> addMember(String teamId, String userId) async => accountPayload(
    await _network.post<Object>(
      '/team/add-member/${_e(teamId)}/',
      data: {'user_id': userId},
    ),
  );

  @override
  Future<void> removeMember(String teamId, String membershipId) async =>
      accountPayload(
        await _network.delete<Object>(
          '/team/remove-member/${_e(teamId)}/${_e(membershipId)}/',
        ),
      );

  @override
  Future<void> createLane(String teamId, String name) async => accountPayload(
    await _network.post<Object>(
      '/team/create-lane/${_e(teamId)}/',
      data: {'name': name.trim()},
    ),
  );
}
