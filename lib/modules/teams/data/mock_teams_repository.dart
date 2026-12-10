part of 'teams_repository.dart';

/// The prototype's two teams. The signed-in preview user leads Tech Team,
/// whose members sit in Frontend, Backend, UX and QA lanes as on the web.
class MockTeamsRepository implements TeamsRepository {
  MockTeamsRepository(this._preview, this._tasks, {String? workspace})
    : _workspace = workspace == null || workspace.isEmpty
          ? _preview.workspace
          : workspace;
  final WorkspacePreview _preview;
  final String _workspace;
  final TasksRepository _tasks;

  /// Lane changes made in the preview, by membership id.
  final _laneChanges = <String, String?>{};

  /// Teams created in the preview, newest last.
  final _created = <TeamDetail>[];

  TeamItem _item(TeamDetail t) => TeamItem(
    id: t.id,
    name: t.name,
    lead: t.leadName,
    color: t.color,
    memberCount: t.members.length,
    preview: [for (final m in t.members) m.name],
  );

  @override
  Future<({String id, String name})> create(TeamDraft draft) async {
    final id = 'mock-team-${_created.length + 1}';
    final lead = draft.lead ?? (id: 'mock-me', name: _me);
    final team = TeamDetail(
      id: id,
      name: draft.name,
      color: '#c4bdf6',
      leadId: lead.id,
      leadName: lead.name,
      members: [
        for (final (i, p) in [
          lead,
          ...draft.members.where((m) => m.id != lead.id),
        ].indexed)
          TeamMember(
            userId: p.id,
            name: p.name,
            lead: i == 0,
            membershipId: '$id-$i',
          ),
      ],
      lanes: [
        for (final (i, lane) in draft.lanes.indexed)
          (id: '$id-lane-$i', name: lane),
      ],
    );
    _created.add(team);
    return (id: id, name: team.name);
  }

  String get _me => '${_preview.firstName} ${_preview.lastName}';

  @override
  Future<TeamDirectory> teams() async => TeamDirectory(_workspace, [
    TeamItem(
      id: 'mock-tech',
      name: 'Tech Team',
      lead: _me,
      color: '#c4bdf6',
      memberCount: 5,
      progress: 8,
      preview: [
        _me,
        'Tunde Bakare',
        'Amaka Eze',
        'Sarah Johnson',
        'David Mensah',
      ],
    ),
    const TeamItem(
      id: 'mock-compliance',
      name: 'Compliance',
      lead: 'Ngozi Adeyemi',
      color: '#5fd3c4',
      memberCount: 3,
      preview: ['Ngozi Adeyemi', 'David Mensah', 'Sarah Johnson'],
    ),
    for (final team in _created) _item(team),
  ]);

  List<TeamMember> _tech() => [
    TeamMember(
      userId: 'mock-me',
      name: _me,
      lead: true,
      title: _preview.jobTitle,
      open: 1,
      membershipId: 'tm-me',
    ),
    const TeamMember(
      userId: 'mock-ae',
      name: 'Amaka Eze',
      lead: false,
      title: 'Frontend Engineer',
      open: 1,
      membershipId: 'tm-ae',
      laneId: 'lane-fe',
    ),
    const TeamMember(
      userId: 'mock-tb',
      name: 'Tunde Bakare',
      lead: false,
      title: 'Backend Engineer',
      open: 1,
      membershipId: 'tm-tb',
      laneId: 'lane-be',
    ),
    const TeamMember(
      userId: 'mock-sj',
      name: 'Sarah Johnson',
      lead: false,
      title: 'Product Designer',
      open: 1,
      membershipId: 'tm-sj',
      laneId: 'lane-ux',
    ),
    const TeamMember(
      userId: 'mock-dm',
      name: 'David Mensah',
      lead: false,
      title: 'QA Engineer',
      open: 2,
      membershipId: 'tm-dm',
      laneId: 'lane-qa',
    ),
  ];

  static const _compliance = [
    TeamMember(
      userId: 'mock-na',
      name: 'Ngozi Adeyemi',
      lead: true,
      title: 'Compliance Lead',
      open: 1,
      membershipId: 'tc-na',
    ),
    TeamMember(
      userId: 'mock-dm',
      name: 'David Mensah',
      lead: false,
      title: 'QA Engineer',
      membershipId: 'tc-dm',
    ),
    TeamMember(
      userId: 'mock-sj',
      name: 'Sarah Johnson',
      lead: false,
      title: 'Product Designer',
      open: 1,
      membershipId: 'tc-sj',
    ),
  ];

  @override
  Future<List<TeamMember>> members(TeamItem team) async =>
      _created.where((t) => t.id == team.id).firstOrNull?.members ??
      (team.id == 'mock-tech' ? _tech() : _compliance);

  @override
  Future<TeamDetail> team(String id) async {
    if (_created.where((t) => t.id == id).firstOrNull case final made?) {
      return made.withMembers([
        for (final m in made.members)
          _laneChanges.containsKey(m.membershipId)
              ? m.withLane(_laneChanges[m.membershipId])
              : m,
      ]);
    }
    final tech = id == 'mock-tech';
    final members = [
      for (final m in tech ? _tech() : _compliance)
        _laneChanges.containsKey(m.membershipId)
            ? m.withLane(_laneChanges[m.membershipId])
            : m,
    ];
    return TeamDetail(
      id: id,
      name: tech ? 'Tech Team' : 'Compliance',
      color: tech ? '#c4bdf6' : '#5fd3c4',
      leadId: tech ? 'mock-me' : 'mock-na',
      leadName: tech ? _me : 'Ngozi Adeyemi',
      description: tech ? 'Product engineering for the customer portal.' : '',
      members: members,
      lanes: tech
          ? const [
              (id: 'lane-fe', name: 'Frontend'),
              (id: 'lane-be', name: 'Backend'),
              (id: 'lane-ux', name: 'UX'),
              (id: 'lane-qa', name: 'QA'),
            ]
          : const [],
      stats: tech
          ? const TeamStats(
              completedMonth: 18,
              onTime: 84,
              firstTime: 72,
              reworkRounds: 1.3,
            )
          : const TeamStats(completedMonth: 6, onTime: 91, firstTime: 88),
    );
  }

  @override
  Future<void> setLane(
    String teamId,
    String membershipId,
    String? laneId,
  ) async => _laneChanges[membershipId] = laneId;

  /// The preview's open tasks, so they open in the task page.
  @override
  Future<List<TaskItem>> tasks(String teamId) async {
    if (teamId != 'mock-tech') return const [];
    final all = (await _tasks.list(TaskScope.all)).tasks;
    return [
      for (final t in all)
        if (t.status != TaskStatus.completed) t,
    ].take(5).toList();
  }

  @override
  Future<List<TeamRoutine>> routines(String teamId) async =>
      teamId == 'mock-tech'
      ? const [
          TeamRoutine(
            id: 'r-standup',
            title: 'Daily Status Update',
            frequency: 'weekdays',
            dueTime: '17:00',
            completion: 92,
          ),
          TeamRoutine(
            id: 'r-review',
            title: 'Weekly code review notes',
            frequency: 'weekly',
            dueTime: '15:00',
            completion: 64,
          ),
          TeamRoutine(
            id: 'r-retro',
            title: 'Sprint retrospective',
            frequency: 'monthly',
            dueTime: '11:00',
            active: false,
            completion: 40,
          ),
        ]
      : const [];

  @override
  Future<List<TeamFile>> files(String teamId) async {
    if (teamId != 'mock-tech') return const [];
    final tasks = await this.tasks(teamId);
    final now = DateTime.now();
    return [
      TeamFile(
        id: 'f-tests',
        name: 'webhook-retry-tests.pdf',
        uploader: 'Tunde Bakare',
        at: now.subtract(const Duration(days: 1)),
        taskId: tasks.firstOrNull?.id,
      ),
      TeamFile(
        id: 'f-checkout',
        name: 'checkout-mockup-v3.png',
        uploader: 'Sarah Johnson',
        at: now.subtract(const Duration(days: 3)),
        taskId: tasks.elementAtOrNull(1)?.id,
      ),
    ];
  }
}
