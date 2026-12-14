part of 'project_access_repository.dart';

typedef _Json = Map<String, dynamic>;

/// [ProjectAccessRepository] over the `/project` API.
class LiveProjectAccess implements ProjectAccessRepository {
  const LiveProjectAccess(this._network);
  final NetworkCallsRepository _network;

  static String _e(String id) => Uri.encodeComponent(id);

  static T _parse<T>(T Function() read) {
    try {
      return read();
    } on TypeError {
      throw const AccountFailure(NetworkFailureType.invalidResponse);
    }
  }

  @override
  Future<void> delete(String projectId) async => accountPayload(
    await _network.delete<Object>('/project/delete-project/${_e(projectId)}/'),
  );

  @override
  Future<List<ProjectInvite>> invites(String projectId) async {
    final body = accountPayload(
      await _network.get<_Json>('/project/get-project/${_e(projectId)}/'),
    );
    return _parse(
      () => [
        for (final i in (body['invites'] as List? ?? const []).cast<_Json>())
          ProjectInvite(
            id: i['id'] as String,
            email: i['email'] as String,
            role: i['role'] as String? ?? 'member',
            expiresAt: DateTime.tryParse(
              i['expires_at'] as String? ?? '',
            )?.toLocal(),
          ),
      ],
    );
  }

  static String _link(Object? body) =>
      body is _Json ? body['invite_url'] as String? ?? '' : '';

  @override
  Future<String> invite(String projectId, String email, String role) async =>
      _link(
        accountPayload(
          await _network.post<Object>(
            '/project/invite-to-project/${_e(projectId)}/',
            data: {'email': email.trim().toLowerCase(), 'role': role},
          ),
        ),
      );

  @override
  Future<void> cancel(String projectId, ProjectInvite invite) async =>
      accountPayload(
        await _network.delete<Object>(
          '/project/cancel-project-invite/${_e(projectId)}/${_e(invite.id)}/',
        ),
      );

  @override
  Future<String> resend(String projectId, ProjectInvite invite) async => _link(
    accountPayload(
      await _network.post<Object>(
        '/project/resend-project-invite/${_e(projectId)}/${_e(invite.id)}/',
      ),
    ),
  );
}
