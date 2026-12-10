part of 'projects_repository.dart';

typedef _Json = Map<String, dynamic>;

/// Projects over the `/project` API. The list carries every figure the
/// cards need, so no project is fetched one by one.
class LiveProjectsRepository implements ProjectsRepository {
  const LiveProjectsRepository(this._network, {this.workspace});

  final NetworkCallsRepository _network;
  final AccountWorkspace? workspace;

  String get _ws {
    final id = workspace?.id;
    if (id == null) throw const AccountFailure(NetworkFailureType.forbidden);
    return Uri.encodeComponent(id);
  }

  @override
  Future<List<ProjectItem>> list() async {
    final page = accountPayload(
      await _network.get<_Json>(
        '/project/list-projects/$_ws/',
        queryParameters: {'page_size': 100},
      ),
    );
    return _parse(
      () => [for (final p in (page['items'] as List).cast<_Json>()) _item(p)],
    );
  }

  @override
  Future<ProjectItem> create(String name) async {
    final body = accountPayload(
      await _network.post<_Json>(
        '/project/create-project/$_ws/',
        data: {'name': name.trim()},
      ),
    );
    return _parse(() => _item(body));
  }

  @override
  Future<ProjectItem> createWithPlan(NewProjectRequest request) async {
    final body = accountPayload(
      await _network.post<_Json>(
        '/project/create-project/$_ws/',
        data: newProjectJson(request),
      ),
    );
    final project = _parse(() => _item(body));
    accountPayload(
      await _network.put<_Json>(
        '/project/update-plan/${Uri.encodeComponent(project.id)}/',
        data: newPlanJson(request, project.id),
      ),
    );
    return project;
  }

  static ProjectItem _item(_Json p) {
    final owner = p['owner'] as _Json?;
    final stats = p['stats'] as _Json? ?? const {};
    final next = p['next_milestone'] as _Json?;
    final due = DateTime.tryParse(next?['due_date'] as String? ?? '');
    return ProjectItem(
      id: p['id'] as String,
      name: p['name'] as String,
      health: ProjectHealth.parse(p['health'] as String? ?? ''),
      owner: [
        owner?['first_name'],
        owner?['last_name'],
      ].whereType<String>().join(' ').trim(),
      progress: (stats['progress'] as num? ?? 0).round(),
      accepted: (stats['first_time_right_rate'] as num? ?? 0).round(),
      milestone: next == null || due == null
          ? null
          : ProjectMilestone(next['name'] as String, due),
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

/// The web app's project colours; a new project takes one at random.
const _colors = ['#6658c0', '#1fa597', '#c98a12', '#d0507a', '#4f8fd8'];

/// The `create-project` body for a new project and its plan.
Map<String, Object?> newProjectJson(NewProjectRequest request) {
  String day(DateTime d) => DateFormat('yyyy-MM-dd').format(d);
  return {
    'name': request.name.trim(),
    if (request.description.trim().isNotEmpty)
      'description': request.description.trim(),
    'owner_id': request.ownerId,
    'member_ids': request.memberIds,
    'health': 'on_track',
    'visibility': 'public',
    'approval_policy': request.approvalPolicy,
    'color': _colors[Random().nextInt(_colors.length)],
    'start_date': day(request.start),
    'target_date': day(request.target),
  };
}

/// The first `update-plan` body for project [projectId].
Map<String, Object?> newPlanJson(
  NewProjectRequest request,
  String projectId,
) => {
  'base_version': 1,
  'plan': {...request.plan, 'project_id': projectId, 'draft': request.draft},
};

/// A project from the API, for screens that already hold project JSON.
ProjectItem projectItemFromJson(Map<String, dynamic> p) =>
    LiveProjectsRepository._item(p);
