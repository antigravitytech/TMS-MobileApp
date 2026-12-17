part of 'projects_repository.dart';

/// The preview's projects, with plans dated around today. New projects are
/// kept for the session.
class MockProjectsRepository implements ProjectsRepository {
  MockProjectsRepository(this.me, {Map<String, ProjectDetail>? plans})
    : _plans = plans ?? {};

  final String me;

  /// Plans the project page reads, so a new project opens on its plan and a
  /// card always shows the same figures as the page.
  final Map<String, ProjectDetail> _plans;
  late final List<ProjectItem> _projects = mockProjects(me);
  var _next = 0;

  @override
  Future<List<ProjectItem>> list([ProjectFilter filter = allProjects]) async =>
      [
        for (final item in _projects)
          if (_plans.putIfAbsent(item.id, () => seedProject(item, me))
              case final detail when _matches(detail, filter))
            cardWithPlan(
              ProjectItem(
                id: item.id,
                name: detail.name,
                health: item.health,
                owner: detail.nameOf(detail.info.ownerId),
                ownerId: detail.info.ownerId,
                outcome: detail.info.description,
                color: detail.info.color,
                createdAt: item.createdAt,
                updatedAt: item.updatedAt,
              ),
              detail.plan,
            ),
      ];

  bool _matches(ProjectDetail p, ProjectFilter filter) =>
      (!filter.mine ||
          p.info.ownerId == me ||
          p.info.members.any((m) => m.userId == me)) &&
      (filter.ownerId == null || p.info.ownerId == filter.ownerId) &&
      (filter.confidential == null ||
          p.info.confidential == filter.confidential);

  void remove(String id) {
    _projects.removeWhere((p) => p.id == id);
    _plans.remove(id);
  }

  ProjectItem _add(ProjectInfo info, ProjectPlan plan) {
    _plans[info.id] = ProjectDetail(
      info: info,
      plan: plan,
      me: me,
      admin: true,
    );
    final item = cardWithPlan(
      ProjectItem(
        id: info.id,
        name: info.name,
        health: ProjectHealth.onTrack,
        owner: info.people[info.ownerId] ?? info.ownerId,
        ownerId: info.ownerId,
        outcome: info.description,
        color: info.color,
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      ),
      plan,
    );
    _projects.add(item);
    return item;
  }

  @override
  Future<ProjectItem> create(String name) async {
    final id = 'mock-new-${_next++}';
    return _add(
      ProjectInfo(
        id: id,
        name: name.trim(),
        ownerId: me,
        people: {me: me},
        members: [mockMember(id, me, owner: me, role: 'project_manager')],
      ),
      ProjectPlan(projectId: id, acceptOwner: me)..log(me, 'Project created'),
    );
  }

  @override
  Future<ProjectItem> createWithPlan(NewProjectRequest request) async {
    final id = 'mock-new-${_next++}';
    final owner = request.ownerId;
    final team = request.members.isEmpty
        ? [
            for (final p in request.memberIds)
              (id: p, role: 'member', title: ''),
          ]
        : request.members;
    return _add(
      ProjectInfo(
        id: id,
        name: request.name.trim(),
        description: request.description.trim(),
        color: request.color ?? projectColors.first,
        confidential: request.confidential,
        start: request.start,
        target: request.target,
        ownerId: owner,
        alternateId: request.alternateId,
        people: {owner: owner, for (final m in team) m.id: m.id},
        members: [
          if (!team.any((m) => m.id == owner))
            mockMember(id, owner, owner: owner, role: 'project_manager'),
          for (final m in team)
            mockMember(id, m.id, owner: owner, role: m.role, title: m.title),
        ],
        invites: [
          for (final i in request.invites)
            ProjectInvite(
              id: 'invite-${i.email}',
              email: i.email,
              role: i.role,
              expiresAt: DateTime.now().add(const Duration(days: 7)),
            ),
        ],
      ),
      ProjectPlan.fromJson({
        ...request.plan,
        'project_id': id,
        'version': 3,
        'draft': false,
      }),
    );
  }
}
