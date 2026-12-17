part of 'projects_repository.dart';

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
  Future<List<ProjectItem>> list([ProjectFilter filter = allProjects]) async {
    final ws = _ws;
    // Cards still show when the plans can't be read.
    final pending = _network
        .get<Object>('/project/list-plans/$ws/')
        .then((r) => projectRows(accountPayload(r)))
        .catchError((Object _) => <Json>[]);
    final page = accountPayload(
      await _network.get<Object>(
        '/project/list-projects/$ws/',
        queryParameters: {
          'page_size': 100,
          if (filter.mine) 'mine': true,
          'team_id': ?filter.teamId,
          'owner_id': ?filter.ownerId,
          if (filter.confidential case final own?)
            'visibility': own ? 'confidential' : 'public',
        },
      ),
    );
    final plans = {
      for (final plan in await pending) jsonText(plan['project_id']): plan,
    };
    return [
      for (final p in projectRows(page))
        if (projectItemFromJson(p) case final item)
          switch (plans[item.id]) {
            final plan? => cardWithPlan(item, ProjectPlan.fromJson(plan)),
            null => item,
          },
    ];
  }

  Future<ProjectItem> _post(Json body) async => projectItemFromJson(
    jsonObject(
      accountPayload(
        await _network.post<Object>(
          '/project/create-project/$_ws/',
          data: body,
        ),
      ),
    ),
  );

  @override
  Future<ProjectItem> create(String name) => _post({'name': name.trim()});

  /// The plan is kept as a draft first, so nothing is lost when publishing
  /// fails: the project page can publish it later.
  @override
  Future<ProjectItem> createWithPlan(NewProjectRequest request) async {
    final project = await _post(newProjectJson(request));
    Future<int> save(int version, {required bool draft}) async {
      final body = jsonObject(
        accountPayload(
          await _network.put<Object>(
            '/project/update-plan/${Uri.encodeComponent(project.id)}/',
            data: {
              'base_version': version,
              'plan': {
                ...request.plan,
                'project_id': project.id,
                'draft': draft,
              },
            },
          ),
        ),
      );
      return jsonNumber(body['version'])?.toInt() ?? version + 1;
    }

    try {
      await save(await save(1, draft: true), draft: false);
    } on Object catch (cause) {
      throw ProjectNotPublished(project, cause);
    }
    return project;
  }
}

/// The web app's project colours; a new project takes one at random unless
/// its owner picked one.
const projectColors = ['#6658c0', '#1fa597', '#c98a12', '#d0507a', '#4f8fd8'];

/// The `create-project` body for a new project.
Json newProjectJson(NewProjectRequest request) => {
  'name': request.name.trim(),
  if (request.description.trim().isNotEmpty)
    'description': request.description.trim(),
  'owner_id': request.ownerId,
  'alternate_owner_id': ?request.alternateId,
  'member_ids': request.members.isEmpty
      ? request.memberIds
      : [for (final m in request.members) m.id],
  if (request.members.isNotEmpty)
    'members': [
      for (final m in request.members)
        {
          'user_id': m.id,
          'role': m.role,
          if (m.title.trim().isNotEmpty) 'title': m.title.trim(),
        },
    ],
  if (request.invites.isNotEmpty)
    'invites': [
      for (final i in request.invites) {'email': i.email, 'role': i.role},
    ],
  'health': 'on_track',
  'visibility': request.confidential ? 'confidential' : 'public',
  'approval_policy': request.approvalPolicy,
  'color':
      request.color ?? projectColors[Random().nextInt(projectColors.length)],
  'start_date': isoDay(request.start),
  'target_date': isoDay(request.target),
};
