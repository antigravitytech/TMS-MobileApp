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

  /// Projects with their plans, so each card shows the same accepted
  /// delivery, tasks done, next milestone and health as the project page.
  /// Without its plan a card falls back to the project's own figures.
  @override
  Future<List<ProjectItem>> list() async {
    final ws = _ws;
    // Cards still show when the plans can't be read.
    final pending = _network
        .get<List<dynamic>>('/project/list-plans/$ws/')
        .then<List<dynamic>?>(accountPayload)
        .catchError((Object _) => null);
    final page = accountPayload(
      await _network.get<_Json>(
        '/project/list-projects/$ws/',
        queryParameters: {'page_size': 100},
      ),
    );
    final plans = await pending;
    final byProject = <String, _Json>{
      for (final plan in (plans ?? const []).whereType<_Json>())
        if (plan['project_id'] case final String id) id: plan,
    };
    return _parse(
      () => [
        for (final p in (page['items'] as List).cast<_Json>())
          _withPlan(p, byProject[p['id']]),
      ],
    );
  }

  static ProjectItem _withPlan(_Json project, _Json? plan) {
    final item = _item(project);
    if (plan == null) return item;
    try {
      final detail = LiveProjectDetailRepository.detailFromJson(
        project,
        plan,
        me: '',
      );
      return withPlan(item, detail, draft: plan['draft'] == true);
    } on Object {
      // A plan this app can't read leaves the server's figures.
      return item;
    }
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
