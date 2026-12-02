part of 'individual_space_repository.dart';

/// The Individual space over `/home/get-space` and `/home/space-action`,
/// with Tasks from the Tasks API. Gigs load separately (`GigsRepository`). The response is
/// projected into the same workspace model the screens already render.
class LiveIndividualSpaceRepository implements IndividualSpaceRepository {
  LiveIndividualSpaceRepository(this._network, {this.workspace});

  final NetworkCallsRepository _network;
  final AccountWorkspace? workspace;

  /// The last server payloads, so an action only replaces the space part.
  final _payloads = <String, Object?>{};
  final _failed = <String>{};

  AccountWorkspace _workspace(String id) {
    final ws = workspace;
    if (ws == null || ws.id != id) {
      throw const AccountFailure(NetworkFailureType.forbidden);
    }
    return ws;
  }

  LocalWorkspace _project(AccountWorkspace ws) =>
      _parse(() => projectLiveWorkspace(LiveHomeData(ws, _payloads, _failed)));

  @override
  Future<LocalWorkspace> load(String workspaceId) async {
    final ws = _workspace(workspaceId);
    final id = Uri.encodeComponent(ws.id);
    final (space, tasks) = await (
      _network.get<Object?>('/home/get-space/$id/'),
      _network.get<Object?>(
        '/task/list-tasks/$id/',
        queryParameters: {
          'scope': 'mine',
          'sort_by': 'due',
          'sort_dir': 'asc',
          'page_size': 100,
        },
      ),
    ).wait;
    requireAuthorizedResponses([space, tasks]);
    // The space itself must load; Tasks may fail on its own.
    _payloads['space'] = _spacePayload(space);
    _failed.clear();
    for (final (key, response) in [('tasks', tasks)]) {
      if (response.hasData) {
        _payloads[key] = response.data;
      } else {
        _payloads.remove(key);
        _failed.add(key);
      }
    }
    return _project(ws);
  }

  Future<LocalWorkspace> _act(
    String workspaceId,
    WorkspaceSection section,
    Map<String, Object?> body,
  ) async {
    final ws = _workspace(workspaceId);
    final module = individualSpaceModules[section];
    if (module == null) throw UnsupportedSpaceSection(section);
    _payloads['space'] = _spacePayload(
      await _network.post<Object?>(
        '/home/space-action/${Uri.encodeComponent(ws.id)}/',
        data: {...body, 'module': module},
      ),
    );
    return _project(ws);
  }

  @override
  Future<LocalWorkspace> add(String workspaceId, WorkspaceRecord record) =>
      _act(workspaceId, record.section, {
        'action': 'add',
        'fields': spaceFields(record),
      });

  @override
  Future<LocalWorkspace> setStatus(
    String workspaceId,
    WorkspaceRecord record,
    WorkspaceStatus status,
  ) => _act(workspaceId, record.section, {
    'action': 'status',
    'item': record.id,
    'status': spaceStatus(status),
  });

  @override
  Future<LocalWorkspace> pay(
    String workspaceId,
    WorkspaceRecord record,
    int amount,
  ) => _act(workspaceId, record.section, {
    'action': 'pay',
    'item': record.id,
    'amount': spaceAmount(amount),
  });

  @override
  Future<LocalWorkspace> remove(String workspaceId, WorkspaceRecord record) =>
      _act(workspaceId, record.section, {
        'action': 'remove',
        'item': record.id,
      });

  static T _parse<T>(T Function() read) {
    try {
      return read();
    } on TypeError {
      throw const AccountFailure(NetworkFailureType.invalidResponse);
    } on FormatException {
      throw const AccountFailure(NetworkFailureType.invalidResponse);
    }
  }

  static Object _spacePayload(ApiResponse<Object?> response) {
    final body = accountPayload(response);
    if (body is! Map<String, dynamic> || body['modules'] is! List) {
      throw const AccountFailure(NetworkFailureType.invalidResponse);
    }
    return body;
  }
}

/// Kobo as the server's decimal naira string.
String spaceAmount(int kobo) {
  final sign = kobo < 0 ? '-' : '';
  final abs = kobo.abs();
  return '$sign${abs ~/ 100}.${(abs % 100).toString().padLeft(2, '0')}';
}

/// The server status for a record status.
String spaceStatus(WorkspaceStatus status) => switch (status) {
  WorkspaceStatus.inProgress => 'doing',
  WorkspaceStatus.done => 'done',
  WorkspaceStatus.confirmed => 'yes',
  WorkspaceStatus.declined => 'no',
  WorkspaceStatus.maybe => 'maybe',
  WorkspaceStatus.pending => 'invited',
  _ => 'open',
};

/// The `add` fields for a record, in the shape the projection reads back:
/// the person is the client for money and time rows and the owner otherwise.
Map<String, Object?> spaceFields(WorkspaceRecord record) {
  final client = const {
    WorkspaceSection.invoices,
    WorkspaceSection.time,
    WorkspaceSection.proposals,
  }.contains(record.section);
  String? day(DateTime? d) => d?.toIso8601String().split('T').first;
  return {
    'title': record.title,
    if (record.section == WorkspaceSection.clients)
      'status': spaceStatus(record.status),
    if (record.section == WorkspaceSection.clients &&
        (record.fields['role'] ?? '').isNotEmpty)
      'role': record.fields['role'],
    if (record.notes.isNotEmpty) 'note': record.notes,
    if (record.person.isNotEmpty) client ? 'client' : 'owner': record.person,
    if (record.group.isNotEmpty) 'group': record.group,
    if (record.date != null) 'date': day(record.date),
    'due': ?record.fields['due'],
    if (record.amount != 0) 'amount': spaceAmount(record.amount),
    if (record.section == WorkspaceSection.time) ...{
      'hours': record.duration / 60,
      'billable': record.flagged,
    },
  };
}
