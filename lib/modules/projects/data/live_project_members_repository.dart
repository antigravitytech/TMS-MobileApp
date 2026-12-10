part of 'project_members_repository.dart';

typedef _Json = Map<String, dynamic>;

/// Members over `get-project`, `add-member` and `remove-member`; candidates
/// are the workspace's active members.
class LiveProjectMembersRepository implements ProjectMembersRepository {
  const LiveProjectMembersRepository(this._network, {this.workspace});

  final NetworkCallsRepository _network;
  final AccountWorkspace? workspace;

  String get _ws {
    final id = workspace?.id;
    if (id == null) throw const AccountFailure(NetworkFailureType.forbidden);
    return Uri.encodeComponent(id);
  }

  static String _name(_Json user) =>
      '${user['first_name'] ?? ''} ${user['last_name'] ?? ''}'.trim();

  static List<_Json> _items(Object? body) => switch (body) {
    final List<dynamic> list => list.cast<_Json>(),
    {'items': final List<dynamic> list} => list.cast<_Json>(),
    _ => throw const FormatException('Expected a list'),
  };

  static ProjectMember _member(_Json m, {String? pm, String? alternate}) {
    final user = m['user'] as _Json;
    final id = user['id'] as String;
    return ProjectMember(
      id: m['id'] as String,
      userId: id,
      name: _name(user),
      detail: user['email'] as String? ?? '',
      role: id == pm
          ? ProjectMemberRole.pm
          : id == alternate
          ? ProjectMemberRole.alternate
          : ProjectMemberRole.member,
      projectRole: id == pm || id == alternate
          ? 'project_manager'
          : m['role'] as String? ?? 'member',
      assigned: (m['assigned_tasks'] as num?)?.toInt() ?? 0,
      completed: (m['completed_tasks'] as num?)?.toInt() ?? 0,
      onTime: (m['on_time_rate'] as num?)?.toDouble() ?? 0,
    );
  }

  @override
  Future<ProjectTeam> load(String projectId) async {
    final id = Uri.encodeComponent(projectId);
    final [project, people] = await Future.wait([
      _network.get<Object>('/project/get-project/$id/'),
      _network.get<Object>(
        '/workspace/list-members/$_ws/',
        queryParameters: {'status': 'active', 'page_size': 100},
      ),
    ]);
    requireAuthorizedResponses([project, people]);
    final body = accountPayload(project) as _Json;
    final everyone = accountPayload(people);
    return _parse(() {
      final pm = (body['owner'] as _Json?)?['id'] as String?;
      final alternate = (body['alternate_owner'] as _Json?)?['id'] as String?;
      final order = {
        ProjectMemberRole.pm: 0,
        ProjectMemberRole.alternate: 1,
        ProjectMemberRole.member: 2,
      };
      return ProjectTeam(
        members: [
          for (final m in _items(body['members'] ?? const []))
            _member(m, pm: pm, alternate: alternate),
        ]..sort((a, b) => order[a.role]!.compareTo(order[b.role]!)),
        candidates: [
          for (final m in _items(everyone))
            if (m['user'] case final _Json user)
              (
                id: user['id'] as String,
                name: _name(user),
                detail: user['email'] as String? ?? '',
              ),
        ],
      );
    });
  }

  @override
  Future<List<ProjectCandidate>> workspacePeople() async {
    final body = accountPayload(
      await _network.get<Object>(
        '/workspace/list-members/$_ws/',
        queryParameters: {'status': 'active', 'page_size': 100},
      ),
    );
    return _parse(
      () => [
        for (final m in _items(body))
          if (m['user'] case final _Json user)
            (
              id: user['id'] as String,
              name: _name(user),
              detail: user['email'] as String? ?? '',
            ),
      ],
    );
  }

  @override
  Future<ProjectMember> add(String projectId, ProjectCandidate person) async {
    final body = accountPayload(
      await _network.post<_Json>(
        '/project/add-member/${Uri.encodeComponent(projectId)}/',
        data: {'user_id': person.id},
      ),
    );
    return _parse(() => _member(body));
  }

  @override
  Future<void> remove(String projectId, ProjectMember member) async {
    accountPayload(
      await _network.delete<Object>(
        '/project/remove-member/${Uri.encodeComponent(projectId)}/'
        '${Uri.encodeComponent(member.id)}/',
      ),
    );
  }

  @override
  Future<ProjectMember> setRole(
    String projectId,
    ProjectMember member,
    String role,
  ) async {
    final body = accountPayload(
      await _network.put<Object>(
        '/project/update-member/${Uri.encodeComponent(projectId)}/'
        '${Uri.encodeComponent(member.id)}/',
        data: {'role': role},
      ),
    );
    // The server answers with the membership; keep what it doesn't say.
    return _parse(
      () => body is _Json && body['user'] is _Json
          ? member.withRole(body['role'] as String? ?? role)
          : member.withRole(role),
    );
  }

  static T _parse<T>(T Function() read) {
    try {
      return read();
    } on TypeError {
      throw const AccountFailure(NetworkFailureType.invalidResponse);
    } on FormatException {
      throw const AccountFailure(NetworkFailureType.invalidResponse);
    }
  }
}
