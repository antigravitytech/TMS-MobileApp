part of 'chores_repository.dart';

typedef _Json = Map<String, dynamic>;

/// The family `chores` space module, with household people from the
/// workspace and points from the family home. Points are awarded with
/// `family-action award_points`; a chore's status doesn't award them.
class LiveChoresRepository implements ChoresRepository {
  LiveChoresRepository(this._network, {required this.workspace});

  final NetworkCallsRepository _network;
  final AccountWorkspace? workspace;

  /// The household from the last load, to name point balances by person.
  List<ChorePerson> _people = const [];

  @override
  bool get pointsFromStatus => false;

  AccountWorkspace _family(String id) {
    final active = workspace;
    if (active?.id != id || active?.kind != 'family') {
      throw const AccountFailure(NetworkFailureType.forbidden);
    }
    return active!;
  }

  String _path(String action, AccountWorkspace space) =>
      '/$action/${Uri.encodeComponent(space.id)}/';

  @override
  Future<ChoresBoard> load(String workspaceId) async {
    final space = _family(workspaceId);
    final (home, family, members, setup, context) = await (
      _network.get<Object?>(_path('home/get-space', space)),
      _network.get<Object?>(_path('home/get-family', space)),
      _network.get<Object?>(
        _path('workspace/list-members', space),
        queryParameters: {'status': 'active', 'page_size': 100},
      ),
      _network.get<Object?>(_path('workspace/get-workspace', space)),
      _network.get<Object?>(_path('people/my-context', space)),
    ).wait;
    requireAuthorizedResponses([home, family, members, setup, context]);
    return _parse(() {
      final people = [
        for (final m in _rows(accountPayload(members)))
          if (m['user'] case final _Json user)
            ChorePerson(
              _name(user),
              userId: user['id'] as String,
              // Members (not owners or admins) are the children.
              kid: m['role'] == 'member',
              earns: true,
              photo: user['photo'] as String?,
            ),
      ];
      final known = {for (final p in people) p.name};
      final workspaceSetup =
          (accountPayload(setup) as _Json)['setup'] as _Json? ?? const {};
      for (final m
          in (workspaceSetup['members'] as List? ?? const []).cast<_Json>()) {
        final name = m['name'] as String? ?? '';
        if (name.isEmpty || known.contains(name)) continue;
        people.add(ChorePerson(name, kid: m['type'] == 'child'));
      }
      _people = people;
      final role = (accountPayload(context) as _Json)['role'];
      return ChoresBoard(
        chores: familyChoresFromSpace(space, accountPayload(home)),
        people: people,
        points: _points(accountPayload(family)),
        canAward: role == 'owner' || role == 'admin',
      );
    });
  }

  @override
  Future<List<WorkspaceRecord>> add(String workspaceId, NewChore chore) =>
      _act(workspaceId, {
        'action': 'add',
        'fields': {
          'title': chore.title,
          'owner': chore.who.name,
          'member': ?chore.who.userId,
          'due': chore.due.toIso8601String().split('T').first,
          'count': chore.points,
          if (chore.note.trim().isNotEmpty) 'note': chore.note.trim(),
        },
      });

  @override
  Future<List<WorkspaceRecord>> setStatus(
    String workspaceId,
    WorkspaceRecord chore,
    WorkspaceStatus status,
  ) => _act(workspaceId, {
    'action': 'status',
    'item': chore.id,
    'status': switch (status) {
      WorkspaceStatus.done => 'done',
      WorkspaceStatus.inProgress => 'doing',
      _ => 'open',
    },
  });

  @override
  Future<Map<String, int>> award(
    String workspaceId,
    ChorePerson person,
    int points,
  ) async {
    final space = _family(workspaceId);
    final userId = person.userId;
    if (userId == null) {
      throw const AccountFailure(NetworkFailureType.validation);
    }
    final body = accountPayload(
      await _network.post<Object?>(
        _path('home/family-action', space),
        data: {'action': 'award_points', 'user_id': userId, 'amount': points},
      ),
    );
    return _parse(() => _points(body));
  }

  Future<List<WorkspaceRecord>> _act(
    String workspaceId,
    Map<String, Object?> payload,
  ) async {
    final space = _family(workspaceId);
    final body = accountPayload(
      await _network.post<Object?>(
        _path('home/space-action', space),
        data: {'module': 'chores', ...payload},
      ),
    );
    return _parse(() => familyChoresFromSpace(space, body));
  }

  /// Points by person name, joining `user_id` to the household.
  Map<String, int> _points(Object? payload) {
    final names = {for (final p in _people) ?p.userId: p.name};
    return {
      for (final row
          in ((payload as _Json)['points'] as List? ?? const []).cast<_Json>())
        ?names[row['user_id']]: (row['points'] as num? ?? 0).toInt(),
    };
  }

  static List<_Json> _rows(Object? body) => switch (body) {
    final List list => list.cast<_Json>(),
    final Map map => (map['items'] as List).cast<_Json>(),
    _ => throw const FormatException(),
  };

  static String _name(_Json user) => [
    user['first_name'],
    user['last_name'],
  ].whereType<String>().where((s) => s.isNotEmpty).join(' ');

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

/// Chores from a space payload: owner, linked user, points (`count`) and
/// a due code for today, tomorrow or this week. Newest first.
List<WorkspaceRecord> familyChoresFromSpace(
  AccountWorkspace space,
  Object? payload,
) {
  final modules = ((payload as _Json)['modules'] as List).cast<_Json>();
  final chores = modules.firstWhere(
    (module) => module['key'] == 'chores',
    orElse: () => throw const FormatException('Missing chores module'),
  );
  final rows = {
    for (final row in (chores['items'] as List).cast<_Json>())
      row['id'] as String: row,
  };
  final projected = projectLiveWorkspace(
    LiveHomeData(space, {
      'space': {
        'modules': [chores],
      },
    }, const {}),
  ).items(WorkspaceSection.chores);
  final today = DateTime.now();
  return [
    for (final chore in projected)
      if (rows[chore.id] case final row?)
        WorkspaceRecord(
          id: chore.id,
          section: WorkspaceSection.chores,
          title: chore.title,
          notes: chore.notes,
          person: chore.person,
          date: chore.date,
          status: chore.status,
          points: (row['count'] as num? ?? 0).toInt(),
          fields: {
            ...chore.fields,
            'member': ?row['member_id'] as String?,
            'dueKey': ?choreDueKey(chore.date, today),
          },
        ),
  ].reversed.toList();
}
