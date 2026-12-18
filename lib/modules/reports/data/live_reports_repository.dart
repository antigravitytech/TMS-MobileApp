part of 'reports_repository.dart';

typedef _Json = Map<String, dynamic>;

/// Daily reports over `/routine` and performance over `/report`.
class LiveReportsRepository implements ReportsRepository {
  const LiveReportsRepository(this._network, {this.workspace});

  final NetworkCallsRepository _network;
  final AccountWorkspace? workspace;

  String get _ws {
    final id = workspace?.id;
    if (id == null) throw const AccountFailure(NetworkFailureType.forbidden);
    return Uri.encodeComponent(id);
  }

  Future<T> _get<T>(String path, [Map<String, dynamic>? query]) async =>
      accountPayload(await _network.get<T>(path, queryParameters: query));

  static String get _today => DateFormat('yyyy-MM-dd').format(DateTime.now());

  @override
  Future<DailyReport?> dailyReport() async {
    final body = await _get<Object>('/routine/list-my-routines/$_ws/');
    final routines = _parse(() => _rows(body));
    final mine = _parse(
      () => routines
          .where((r) => (r['routine'] as _Json)['kind'] == 'report')
          .firstOrNull,
    );
    if (mine == null) return null;
    final routine = mine['routine'] as _Json;
    final occurrence = mine['current_occurrence'] as _Json? ?? const {};
    final canLog = occurrence['can_log'] == true;
    // The list doesn't carry the questions, so fetch this one routine.
    final detail = await _get<_Json>(
      '/routine/get-routine/${Uri.encodeComponent(routine['id'] as String)}/',
    );
    return _parse(
      () => DailyReport(
        routineId: routine['id'] as String,
        title: routine['title'] as String? ?? '',
        dueTime: routine['due_time'] as String? ?? '',
        date: occurrence['date'] as String? ?? _today,
        canLog: canLog,
        submissionRestriction: canLog
            ? null
            : switch (occurrence['state']) {
                'notyet' || 'upcoming' => ReportSubmissionRestriction.notOpen,
                'closed' => ReportSubmissionRestriction.closed,
                'missed' => ReportSubmissionRestriction.missed,
                _ when occurrence.isEmpty =>
                  ReportSubmissionRestriction.noOccurrence,
                _ => ReportSubmissionRestriction.unavailable,
              },
        sent: occurrence['log'] != null,
        fields: [
          for (final f in (detail['fields'] as List).cast<_Json>())
            ReportField(
              id: f['id'] as String,
              label: f['label'] as String? ?? '',
              type: f['field_type'] as String? ?? 'long',
              required: f['required'] == true,
              options: (f['options'] as List? ?? const [])
                  .whereType<String>()
                  .toList(),
            ),
        ],
      ),
    );
  }

  @override
  Future<void> send(DailyReport report, Map<String, Object> answers) async {
    accountPayload(
      await _network.post<Object?>(
        '/routine/submit-log/${Uri.encodeComponent(report.routineId)}/',
        data: {'occurrence_date': report.date, 'answers': answers},
      ),
    );
  }

  @override
  Future<TeamReports?> team() async {
    final ws = _ws;
    final today = _today;
    final [statusResponse, summariesResponse] = await Future.wait([
      _network.get<Object>(
        '/routine/team-status/$ws/',
        queryParameters: {'occurrence_date': today},
      ),
      _network.get<Object>(
        '/routine/list-summaries/$ws/',
        queryParameters: {'days': 7},
      ),
    ]);
    requireAuthorizedResponses([statusResponse, summariesResponse]);
    // The roster endpoint is manager-only; the summaries endpoint applies its
    // own visibility rules and can return logs even when no routine is due.
    final status = statusResponse.statusCode == 403
        ? const <_Json>[]
        : _parse(() => _rows(accountPayload(statusResponse)));
    final summaries = _parse(() => _rows(accountPayload(summariesResponse)));
    final (rosters, members, byUser, date) = _parse(() {
      final rosters = status.where((r) => (r['members'] as List).isNotEmpty);
      final members = <String, _Json>{};
      for (final routine in rosters) {
        for (final member in (routine['members'] as List).cast<_Json>()) {
          final id = (member['user'] as _Json)['id'] as String;
          if (!members.containsKey(id) || member['logged'] == true) {
            members[id] = member;
          }
        }
      }
      final submitted = summaries.where((row) => row['submitted'] == true);
      final dates = submitted.map((row) => row['date'] as String).toList()
        ..sort();
      final date = members.isNotEmpty ? today : dates.lastOrNull;
      final byUser = {
        for (final row in submitted)
          if (row['date'] == date) row['user_id'] as String: row,
      };
      return (rosters.toList(), members, byUser, date);
    });
    if (members.isEmpty && byUser.isEmpty) return null;

    final missing = byUser.keys.where((id) => !members.containsKey(id)).toSet();
    final names = missing.isEmpty
        ? const <String, String>{}
        : await _names(ws, missing);
    return _parse(
      () => TeamReports(
        title: rosters.length == 1 && missing.isEmpty
            ? (rosters.single['routine'] as _Json)['title'] as String? ?? ''
            : '',
        date: date == null || date == today ? null : DateTime.parse(date),
        hasCompleteRoster: members.isNotEmpty && missing.isEmpty,
        people: [
          for (final id in {...members.keys, ...byUser.keys})
            TeamReport(
              name: members.containsKey(id)
                  ? _name(members[id]!['user'] as _Json)
                  : names[id] ?? '',
              photo: (members[id]?['user'] as _Json?)?['photo'] as String?,
              sent: byUser.containsKey(id) || members[id]?['logged'] == true,
              late: (byUser[id]?['late'] ?? members[id]?['late']) == true,
              done: byUser[id]?['done'] as String? ?? '',
              blockers: byUser[id]?['blockers'] as String? ?? '',
            ),
        ],
      ),
    );
  }

  static String _name(_Json user) => [
    user['first_name'],
    user['last_name'],
  ].whereType<String>().join(' ').trim();

  Future<Map<String, String>> _names(String ws, Set<String> ids) async {
    final names = <String, String>{};
    var page = 1;
    while (true) {
      final response = await _network.get<_Json>(
        '/people/list-people/$ws/',
        queryParameters: {'page': page, 'page_size': 100},
      );
      if (response.statusCode == 403) return names;
      final data = accountPayload(response);
      _parse(() {
        for (final user in _rows(data)) {
          final id = user['id'];
          if (id is String && ids.contains(id)) names[id] = _name(user);
        }
      });
      final total = data['total_pages'];
      if (names.length == ids.length || total is! int || page >= total) {
        return names;
      }
      page++;
    }
  }

  @override
  Future<Performance> performance({
    required bool team,
    required ReportPeriod period,
  }) async {
    final o = await _get<_Json>('/report/get-overview/$_ws/', {
      'scope': team ? 'team' : 'me',
      'preset': period.preset,
    });
    return _parse(() {
      final p = o['period'] as _Json;
      return Performance(
        from: DateTime.parse(p['date_from'] as String),
        to: DateTime.parse(p['date_to'] as String),
        metrics: [
          for (final m in (o['metrics'] as List).cast<_Json>())
            PerfMetric(
              m['key'] as String,
              m['value'] as num? ?? 0,
              m['delta'] as num? ?? 0,
              unit: m['unit'] as String? ?? '',
            ),
        ],
        weekly: [
          for (final w in (o['weekly'] as List? ?? const []).cast<_Json>())
            (
              w['label'] as String? ?? '',
              w['completed'] as int? ?? 0,
              w['returned'] as int? ?? 0,
            ),
        ],
        attention: [
          for (final a in (o['attention'] as List? ?? const []).cast<_Json>())
            (
              '${a['reference'] ?? ''} · ${a['title'] ?? ''}',
              a['meta'] as String? ?? '',
            ),
        ],
      );
    });
  }

  /// A plain array, or the `items` of a page.
  static List<_Json> _rows(Object body) =>
      (body is Map ? body['items'] as List : body as List).cast<_Json>();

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
