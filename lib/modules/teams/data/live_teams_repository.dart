part of 'teams_repository.dart';

typedef _Json = Map<String, dynamic>;

/// Teams over the `/team` API.
class LiveTeamsRepository implements TeamsRepository {
  const LiveTeamsRepository(this._network, {this.workspace});

  final NetworkCallsRepository _network;
  final AccountWorkspace? workspace;

  @override
  Future<TeamDirectory> teams() async {
    final ws = workspace;
    if (ws == null) throw const AccountFailure(NetworkFailureType.forbidden);
    final page = accountPayload(
      await _network.get<_Json>(
        '/team/list-teams/${Uri.encodeComponent(ws.id)}/',
        queryParameters: {'page_size': 100},
      ),
    );
    return _parse(
      () => TeamDirectory(ws.name, [
        for (final t in (page['items'] as List).cast<_Json>())
          TeamItem(
            id: t['id'] as String,
            name: t['name'] as String,
            lead: _name(t['lead']),
            color: t['color'] as String? ?? '#6658c0',
            memberCount: t['member_count'] as int? ?? 0,
            progress: ((t['stats'] as _Json?)?['weekly_progress'] as num? ?? 0)
                .round(),
            preview: [
              for (final p in (t['member_preview'] as List? ?? const []))
                _name(p),
            ],
            previewPhotos: [
              for (final p in (t['member_preview'] as List? ?? const []))
                _photo(p),
            ],
          ),
      ]),
    );
  }

  @override
  Future<List<TeamMember>> members(TeamItem team) async {
    final page = accountPayload(
      await _network.get<_Json>(
        '/team/list-members/${Uri.encodeComponent(team.id)}/',
        queryParameters: {'page_size': 100},
      ),
    );
    final members = _parse(
      () => [
        for (final m in (page['items'] as List).cast<_Json>())
          TeamMember(
            userId: (m['user'] as _Json)['id'] as String,
            name: _name(m['user']),
            photo: _photo(m['user']),
            lead: m['role'] == 'lead',
            open: m['in_progress_tasks'] as int? ?? 0,
          ),
      ],
    );
    // The lead first, as on the design.
    return [...members.where((m) => m.lead), ...members.where((m) => !m.lead)];
  }

  @override
  Future<({String id, String name})> create(TeamDraft draft) async {
    final t = accountPayload(
      await _network.post<_Json>(
        '/team/create-team/$_ws/',
        data: {
          'name': draft.name,
          'lead_id': ?draft.lead?.id,
          'member_ids': [for (final m in draft.members) m.id],
          'lanes': draft.lanes,
        },
      ),
    );
    return _parse(() => (id: t['id'] as String, name: t['name'] as String));
  }

  String get _ws {
    final id = workspace?.id;
    if (id == null) throw const AccountFailure(NetworkFailureType.forbidden);
    return Uri.encodeComponent(id);
  }

  static List<_Json> _items(Object? body) => switch (body) {
    final List<dynamic> list => list.cast<_Json>(),
    {'items': final List<dynamic> list} => list.cast<_Json>(),
    _ => throw TypeError(),
  };

  @override
  Future<TeamDetail> team(String id) async {
    final t = accountPayload(
      await _network.get<_Json>('/team/get-team/${Uri.encodeComponent(id)}/'),
    );
    return _parse(() {
      final stats = t['stats'] as _Json? ?? const {};
      double rate(String key) => (stats[key] as num? ?? 0).toDouble();
      final members = [
        for (final m in _items(t['members'] ?? const []))
          TeamMember(
            userId: (m['user'] as _Json)['id'] as String,
            name: _name(m['user']),
            photo: _photo(m['user']),
            lead: m['role'] == 'lead',
            open: m['in_progress_tasks'] as int? ?? 0,
            membershipId: m['id'] as String,
            laneId: (m['lane'] as _Json?)?['id'] as String?,
          ),
      ];
      return TeamDetail(
        id: t['id'] as String,
        name: t['name'] as String,
        color: t['color'] as String? ?? '#6658c0',
        description: t['description'] as String? ?? '',
        leadId: (t['lead'] as _Json?)?['id'] as String? ?? '',
        leadName: _name(t['lead']),
        members: [
          ...members.where((m) => m.lead),
          ...members.where((m) => !m.lead),
        ],
        lanes: [
          for (final l in _items(t['lanes'] ?? const []))
            (id: l['id'] as String, name: l['name'] as String),
        ],
        stats: TeamStats(
          completedMonth: (stats['completed_this_month'] as num? ?? 0).toInt(),
          onTime: rate('on_time_rate'),
          firstTime: rate('first_time_right_rate'),
          reworkRounds: rate('avg_rework_rounds'),
        ),
      );
    });
  }

  @override
  Future<void> setLane(
    String teamId,
    String membershipId,
    String? laneId,
  ) async {
    accountPayload(
      await _network.patch<Object>(
        '/team/set-member-lane/${Uri.encodeComponent(teamId)}/'
        '${Uri.encodeComponent(membershipId)}/',
        data: {'lane_id': laneId},
      ),
    );
  }

  @override
  Future<List<TaskItem>> tasks(String teamId) async {
    final body = accountPayload(
      await _network.get<_Json>(
        '/task/list-tasks/$_ws/',
        queryParameters: {
          'scope': 'all',
          'team_id': teamId,
          'status': ['not_started', 'in_progress', 'submitted', 'returned'],
          'sort_by': 'due',
          'sort_dir': 'asc',
          'page_size': 100,
        },
      ),
    );
    return _parse(() => [for (final t in _items(body)) taskItemFromJson(t)]);
  }

  @override
  Future<List<TeamRoutine>> routines(String teamId) async {
    final body = accountPayload(
      await _network.get<_Json>(
        '/routine/list-routines/$_ws/',
        queryParameters: {'team_id': teamId, 'page_size': 100},
      ),
    );
    return _parse(
      () => [
        for (final r in _items(body))
          TeamRoutine(
            id: r['id'] as String,
            title: r['title'] as String? ?? '',
            frequency: r['frequency'] as String? ?? 'weekdays',
            dueTime: r['due_time'] as String? ?? '',
            active: r['active'] as bool? ?? true,
            completion: (r['completion_rate'] as num? ?? 0).toDouble(),
          ),
      ],
    );
  }

  @override
  Future<List<TeamFile>> files(String teamId) async {
    final body = accountPayload(
      await _network.get<_Json>(
        '/file/list-files/$_ws/',
        queryParameters: {'team_id': teamId, 'page_size': 100},
      ),
    );
    return _parse(
      () => [
        for (final f in _items(body))
          TeamFile(
            id: f['id'] as String,
            name: f['file_name'] as String? ?? '',
            uploader: _name(f['uploaded_by']),
            at:
                DateTime.tryParse(f['created_at'] as String? ?? '') ??
                DateTime.now(),
            taskId: (f['task'] as _Json?)?['id'] as String?,
          ),
      ],
    );
  }

  static String _name(Object? person) => person is _Json
      ? [
          person['first_name'],
          person['last_name'],
        ].whereType<String>().join(' ').trim()
      : '';

  static String? _photo(Object? person) =>
      person is _Json ? person['photo'] as String? : null;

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
