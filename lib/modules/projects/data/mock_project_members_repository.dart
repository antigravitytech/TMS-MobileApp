part of 'project_members_repository.dart';

/// Preview memberships built from each project's plan people, kept for the
/// session. Adding or removing someone also updates the plan's people, so
/// they show up in the plan's pickers. Makes no network requests.
class MockProjectMembersRepository implements ProjectMembersRepository {
  MockProjectMembersRepository(
    this._projects, {
    required this.me,
    required this.plans,
    required this.store,
  });

  final ProjectsRepository _projects;

  /// The preview user's name, which is also their id here.
  final String me;

  /// The preview's saved plans, and memberships by project id.
  final Map<String, ProjectDetail> plans;
  final Map<String, List<ProjectMember>> store;

  /// The preview workspace's people.
  static const _workspace = [
    ('Sarah Johnson', 'Product designer'),
    ('Tunde Bakare', 'Backend engineer'),
    ('Amaka Eze', 'QA lead'),
    ('David Mensah', 'Frontend engineer'),
    ('Ngozi Adeyemi', 'Data analyst'),
    ('Kemi Oladipo', 'Customer success'),
    ('Musa Danjuma', 'Finance'),
    ('Femi Akande', 'DevOps engineer'),
  ];

  static String _detail(String name) =>
      _workspace.where((p) => p.$1 == name).firstOrNull?.$2 ?? '';

  Future<List<ProjectMember>> _members(String projectId) async {
    if (store[projectId] case final saved?) return saved;
    final ProjectItem project = (await _projects.list()).firstWhere(
      (p) => p.id == projectId,
    );
    final names = {
      project.owner,
      ...?plans[projectId]?.people.values,
      if (plans[projectId] == null) ...['Sarah Johnson', 'Tunde Bakare'],
    };
    var n = 0;
    return store[projectId] = [
      for (final name in names)
        ProjectMember(
          id: 'm-$projectId-${n++}',
          userId: name,
          name: name,
          detail: _detail(name),
          role: name == project.owner
              ? ProjectMemberRole.pm
              : ProjectMemberRole.member,
          assigned: 3 + name.length % 5,
          completed: 1 + name.length % 3,
          onTime: 70 + (name.length * 7) % 30,
        ),
    ];
  }

  void _syncPlan(String projectId, List<ProjectMember> members) {
    final plan = plans[projectId];
    if (plan == null) return;
    plans[projectId] = plan.copyWith(
      people: {for (final m in members) m.userId: m.name},
    );
  }

  @override
  Future<ProjectTeam> load(String projectId) async => ProjectTeam(
    members: List.of(await _members(projectId)),
    candidates: [
      for (final (name, job) in _workspace) (id: name, name: name, detail: job),
    ],
  );

  @override
  Future<List<ProjectCandidate>> workspacePeople() async => [
    (id: me, name: me, detail: ''),
    for (final (name, job) in _workspace)
      if (name != me) (id: name, name: name, detail: job),
  ];

  @override
  Future<ProjectMember> add(String projectId, ProjectCandidate person) async {
    final members = await _members(projectId);
    if (members.any((m) => m.userId == person.id)) {
      throw const AccountFailure(NetworkFailureType.conflict);
    }
    final member = ProjectMember(
      id: 'm-$projectId-${person.id}',
      userId: person.id,
      name: person.name,
      detail: person.detail,
    );
    store[projectId] = [...members, member];
    _syncPlan(projectId, store[projectId]!);
    return member;
  }

  @override
  Future<ProjectMember> setRole(
    String projectId,
    ProjectMember member,
    String role,
  ) async {
    if (!member.roleChangeable) {
      throw const AccountFailure(NetworkFailureType.conflict);
    }
    final updated = member.withRole(role);
    store[projectId] = [
      for (final m in await _members(projectId))
        m.id == member.id ? updated : m,
    ];
    return updated;
  }

  @override
  Future<void> remove(String projectId, ProjectMember member) async {
    if (!member.removable) {
      throw const AccountFailure(NetworkFailureType.conflict);
    }
    final members = await _members(projectId);
    store[projectId] = [
      for (final m in members)
        if (m.id != member.id) m,
    ];
    _syncPlan(projectId, store[projectId]!);
  }
}
