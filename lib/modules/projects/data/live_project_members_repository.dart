import '../../../core/network/api_response.dart';
import '../../../core/network/network_calls_repository.dart';
import '../../authentication/domain/account.dart';
import '../domain/plan_json.dart';
import '../domain/project_members.dart';
import 'project_json.dart';
import 'project_members_repository.dart';

/// Members and invitations over the `/project` API; the people to choose
/// from are the workspace's active members.
class LiveProjectMembersRepository implements ProjectMembersRepository {
  const LiveProjectMembersRepository(this._network, {this.workspace});

  final NetworkCallsRepository _network;
  final AccountWorkspace? workspace;

  static String _e(String id) => Uri.encodeComponent(id);

  static String _link(Object? body) => jsonText(jsonObject(body)['invite_url']);

  @override
  Future<List<ProjectCandidate>> workspacePeople() async {
    final id = workspace?.id;
    if (id == null) throw const AccountFailure(NetworkFailureType.forbidden);
    final body = accountPayload(
      await _network.get<Object>(
        '/workspace/list-members/${_e(id)}/',
        queryParameters: {'status': 'active', 'page_size': 100},
      ),
    );
    return [
      for (final m in projectRows(body))
        if (m['is_guest'] != true)
          if (jsonObject(m['user']) case final user
              when jsonMaybe(user['id']) != null)
            (
              id: jsonText(user['id']),
              name: projectPerson(user),
              detail: jsonText(user['email']),
              photo: jsonMaybe(user['photo']),
            ),
    ];
  }

  @override
  Future<void> add(
    String projectId,
    String userId, {
    required String role,
    String title = '',
  }) async => accountPayload(
    await _network.post<Object>(
      '/project/add-member/${_e(projectId)}/',
      data: {
        'user_id': userId,
        'role': role,
        if (title.trim().isNotEmpty) 'title': title.trim(),
      },
    ),
  );

  @override
  Future<void> update(
    String projectId,
    ProjectMember member, {
    String? role,
    String? title,
  }) async => accountPayload(
    await _network.put<Object>(
      '/project/update-member/${_e(projectId)}/${_e(member.id)}/',
      data: {
        'role': ?role,
        if (title != null) 'title': title.trim().isEmpty ? null : title.trim(),
      },
    ),
  );

  @override
  Future<void> remove(String projectId, ProjectMember member) async =>
      accountPayload(
        await _network.delete<Object>(
          '/project/remove-member/${_e(projectId)}/${_e(member.id)}/',
        ),
      );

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
  Future<void> cancelInvite(String projectId, ProjectInvite invite) async =>
      accountPayload(
        await _network.delete<Object>(
          '/project/cancel-project-invite/${_e(projectId)}/${_e(invite.id)}/',
        ),
      );

  @override
  Future<String> resendInvite(String projectId, ProjectInvite invite) async =>
      _link(
        accountPayload(
          await _network.post<Object>(
            '/project/resend-project-invite/${_e(projectId)}/'
            '${_e(invite.id)}/',
          ),
        ),
      );

  @override
  Future<List<MyProjectInvite>> myInvites() async => [
    for (final i in projectRows(
      accountPayload(await _network.get<Object>('/project/list-my-invites/')),
    ))
      if (jsonMaybe(i['token']) case final token?)
        (
          token: token,
          project: jsonText(i['project_name']),
          color: jsonText(i['project_color']),
          workspace: jsonText(i['workspace_name']),
          from: projectPerson(i['invited_by']),
          role: jsonText(i['role'], 'member'),
        ),
  ];

  @override
  Future<JoinedProject?> answer(
    MyProjectInvite invite, {
    required bool accept,
  }) async {
    final body = jsonObject(
      accountPayload(
        await _network.post<Object>(
          '/project/respond-invite/${_e(invite.token)}/',
          data: {'accept': accept},
        ),
      ),
    );
    final project = jsonMaybe(body['project_id']);
    return !accept || project == null
        ? null
        : (projectId: project, workspaceId: jsonText(body['workspace_id']));
  }

  @override
  Future<void> deleteProject(String projectId) async => accountPayload(
    await _network.delete<Object>('/project/delete-project/${_e(projectId)}/'),
  );
}
