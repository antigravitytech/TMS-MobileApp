part of 'project_sharing_repository.dart';

typedef _Json = Map<String, dynamic>;

class LiveProjectSharingRepository implements ProjectSharingRepository {
  const LiveProjectSharingRepository(this._network, {required this.workspace});

  final NetworkCallsRepository _network;
  final AccountWorkspace? workspace;

  String _workspace(String id) {
    final active = workspace;
    if (active?.id != id ||
        active?.kind != 'individual' ||
        active?.approval != 'approved') {
      throw const AccountFailure(NetworkFailureType.forbidden);
    }
    return Uri.encodeComponent(id);
  }

  @override
  Future<List<ClientCollaborator>> collaborators(String workspaceId) async {
    final body = accountPayload(
      await _network.get<List<dynamic>>(
        '/share/list-collaborators/${_workspace(workspaceId)}/',
      ),
    );
    return _parse(() {
      final result = <ClientCollaborator>[];
      for (final person in body.cast<_Json>()) {
        if (person['role'] != 'client') continue;
        final projects = [
          for (final edge in (person['access'] as List).cast<_Json>())
            if (edge['resource_type'] == 'project')
              (
                project: (
                  id: _required(edge['resource_id']),
                  name: _required(edge['resource_name']),
                ),
                level: ShareLevel.values.byName(_required(edge['level'])),
              ),
        ];
        if (projects.isEmpty) continue;
        result.add(
          ClientCollaborator(
            email: _required(person['email']),
            user: _user(person['user']),
            pending: _pending(person['status']),
            projects: List.unmodifiable(projects),
          ),
        );
      }
      return List.unmodifiable(result);
    });
  }

  @override
  Future<List<Collaborator>> people(String workspaceId) async {
    final body = accountPayload(
      await _network.get<List<dynamic>>(
        '/share/list-collaborators/${_workspace(workspaceId)}/',
      ),
    );
    return _parse(
      () => List.unmodifiable([
        for (final person in body.cast<_Json>())
          Collaborator(
            email: _required(person['email']),
            user: _user(person['user']),
            pending: _pending(person['status']),
            isClient: person['role'] == 'client',
            permissions: _permissions(person['client_can']),
            access: List.unmodifiable([
              for (final edge
                  in (person['access'] as List? ?? const []).cast<_Json>())
                (
                  entryId: _required(edge['entry_id']),
                  item: (
                    type: ShareTarget.values.byName(
                      _required(edge['resource_type']),
                    ),
                    id: _required(edge['resource_id']),
                    name: _required(edge['resource_name']),
                  ),
                  level: ShareLevel.values.byName(_required(edge['level'])),
                ),
            ]),
          ),
      ]),
    );
  }

  @override
  Future<List<ShareProject>> tasks(String workspaceId) async {
    final body = accountPayload(
      await _network.get<_Json>(
        '/task/list-tasks/${_workspace(workspaceId)}/',
        queryParameters: {'page_size': 50},
      ),
    );
    return _parse(
      () => List.unmodifiable([
        for (final task in (body['items'] as List).cast<_Json>())
          (id: _required(task['id']), name: _required(task['title'])),
      ]),
    );
  }

  @override
  Future<List<ShareProject>> projects(String workspaceId) async {
    final path = '/project/list-projects/${_workspace(workspaceId)}/';
    final projects = <ShareProject>[];
    var totalPages = 1;
    for (var page = 1; page <= totalPages; page++) {
      final body = accountPayload(
        await _network.get<_Json>(
          path,
          queryParameters: {'page': page, 'page_size': 100},
        ),
      );
      _parse(() {
        totalPages = body['total_pages'] as int? ?? page;
        for (final project in (body['items'] as List).cast<_Json>()) {
          projects.add((
            id: _required(project['id']),
            name: _required(project['name']),
          ));
        }
      });
    }
    return List.unmodifiable(projects);
  }

  @override
  Future<String> workspaceRole(String workspaceId) async {
    final body = accountPayload(
      await _network.get<_Json>(
        '/people/my-context/${_workspace(workspaceId)}/',
      ),
    );
    return _parse(() => _required(body['role']));
  }

  @override
  Future<ProjectAccess> access(
    String workspaceId,
    String projectId, {
    ShareTarget type = ShareTarget.project,
  }) async {
    _workspace(workspaceId);
    final body = accountPayload(
      await _network.get<_Json>(
        '/share/get-access/${type.name}/${Uri.encodeComponent(projectId)}/',
      ),
    );
    return _parse(() => _access(body, projectId, type));
  }

  @override
  Future<ProjectAccess> update(
    String workspaceId,
    String projectId,
    Map<String, Object?> change, {
    ShareTarget type = ShareTarget.project,
  }) async {
    _workspace(workspaceId);
    final body = accountPayload(
      await _network.post<_Json>(
        '/share/update-access/${type.name}/${Uri.encodeComponent(projectId)}/',
        data: change,
      ),
    );
    return _parse(() => _access(body, projectId, type));
  }

  static Set<ClientPermission> _permissions(Object? codes) => Set.unmodifiable([
    for (final permission in (codes as List? ?? const []))
      ClientPermission.values.byName(_required(permission)),
  ]);

  static ProjectAccess _access(_Json data, String projectId, ShareTarget type) {
    if (data['resource_type'] != type.name ||
        data['resource_id'] != projectId) {
      throw const FormatException();
    }
    return ProjectAccess(
      project: (id: projectId, name: _required(data['resource_name'])),
      ownerId: _required((data['owner'] as _Json)['id']),
      linkLevel: ShareLevel.values.byName(_required(data['link_level'])),
      entries: List.unmodifiable([
        for (final person in (data['people'] as List).cast<_Json>())
          ProjectAccessEntry(
            id: _required(person['id']),
            email: _required(person['email']),
            user: _user(person['user']),
            level: ShareLevel.values.byName(_required(person['level'])),
            pending: _pending(person['status']),
            isClient: person['role'] == 'client',
            permissions: _permissions(person['client_can']),
          ),
      ]),
    );
  }

  static ClientIdentity? _user(Object? user) {
    if (user == null) return null;
    final person = user as _Json;
    final name = [person['first_name'], person['last_name']]
        .whereType<String>()
        .where((name) => name.trim().isNotEmpty)
        .join(' ')
        .trim();
    return (
      id: _required(person['id']),
      name: name,
      photo: person['photo'] as String?,
    );
  }

  static bool _pending(Object? status) => switch (status) {
    'pending' => true,
    'active' => false,
    _ => throw const FormatException(),
  };

  static String _required(Object? value) {
    if (value is! String || value.trim().isEmpty) throw const FormatException();
    return value;
  }

  static T _parse<T>(T Function() read) {
    try {
      return read();
    } on TypeError {
      throw const AccountFailure(NetworkFailureType.invalidResponse);
    } on ArgumentError {
      throw const AccountFailure(NetworkFailureType.invalidResponse);
    } on FormatException {
      throw const AccountFailure(NetworkFailureType.invalidResponse);
    }
  }
}
