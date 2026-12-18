part of 'live_admin_repository.dart';

/// Routine management over `/routine`, for owners and admins.
mixin _LiveRoutines {
  NetworkCallsRepository get _network;
  String get _ws;
  Future<T> _get<T>(String path, [Map<String, dynamic>? query]);

  static Routine _routine(_Json r) => Routine(
    id: r['id'] as String,
    title: r['title'] as String? ?? '',
    kind: RoutineKind.values.byName(r['kind'] as String? ?? 'report'),
    active: r['active'] != false,
    scope: RoutineScope.values.byName(r['assignee_scope'] as String? ?? 'all'),
    teamId: r['team_id'] as String?,
    teamName: r['team_name'] as String? ?? '',
    userId: r['user_id'] as String?,
    userName: r['user_name'] as String? ?? '',
    frequency: RoutineFrequency.values.byName(
      r['frequency'] as String? ?? 'weekdays',
    ),
    weekday: r['weekday'] as String?,
    dueTime: r['due_time'] as String? ?? '17:00',
    lateAllowed: r['late_policy'] != 'block',
    lateDays: (r['late_days'] as num?)?.toInt() ?? 0,
    managerReview: r['review_mode'] == 'manager',
    allowAttachments: r['allow_attachments'] == true,
    priority: r['task_priority'] as String? ?? 'medium',
    description: r['task_description'] as String? ?? '',
    memberCount: (r['member_count'] as num?)?.toInt() ?? 0,
    completionRate: (r['completion_rate'] as num?)?.toDouble(),
    fields: [
      for (final f in (r['fields'] as List? ?? const []).cast<_Json>())
        RoutineField(
          id: f['id'] as String?,
          label: f['label'] as String? ?? '',
          type: RoutineFieldType.values.byName(
            f['field_type'] as String? ?? 'long',
          ),
          required: f['required'] == true,
          options: [for (final o in f['options'] as List? ?? const []) '$o'],
        ),
    ],
  );

  static _Json _body(Routine r) => {
    'title': r.title,
    'kind': r.kind.name,
    'active': r.active,
    'assignee_scope': r.scope.name,
    'team_id': r.scope == RoutineScope.team ? r.teamId : null,
    'user_id': r.scope == RoutineScope.person ? r.userId : null,
    'frequency': r.frequency.name,
    'weekday':
        r.frequency == RoutineFrequency.weekly ||
            r.frequency == RoutineFrequency.monthly
        ? r.weekday ?? routineWeekdays.first
        : null,
    'due_time': r.dueTime,
    'opens_before_minutes': 0,
    'late_policy': r.lateAllowed ? 'flag' : 'block',
    'late_days': r.lateAllowed ? r.lateDays : 0,
    'review_mode': r.managerReview ? 'manager' : 'none',
    'allow_attachments': r.allowAttachments,
    if (r.kind == RoutineKind.task) ...{
      'task_priority': r.priority,
      'task_description': r.description.isEmpty ? null : r.description,
    },
    if (r.kind == RoutineKind.report)
      'fields': [
        for (final (i, f) in r.fields.indexed)
          {
            'id': ?f.id,
            'label': f.label,
            'field_type': f.type.name,
            'required': f.required,
            'options': f.options,
            'position': i,
          },
      ],
  };

  String _rid(Routine r) => Uri.encodeComponent(r.id);

  /// Today's occurrence unless it's logged, missed ones I can still catch
  /// up on, and the next one, each at the routine's due time.
  Future<List<RoutineDue>> myRoutineDates() async {
    final body = await _get<Object>('/routine/list-my-routines/$_ws/');
    return _parse(() {
      final out = <RoutineDue>[];
      for (final item in _rows(body)) {
        final r = item['routine'] as _Json;
        final p = (r['due_time'] as String? ?? '17:00').split(':');
        RoutineDue? at(Object? date, {bool overdue = false}) {
          final d = DateTime.tryParse(date as String? ?? '');
          if (d == null) return null;
          return (
            routineId: r['id'] as String,
            title: r['title'] as String? ?? '',
            kind: r['kind'] == 'task' ? RoutineKind.task : RoutineKind.report,
            at: DateTime(
              d.year,
              d.month,
              d.day,
              int.tryParse(p.first) ?? 17,
              int.tryParse(p.elementAtOrNull(1) ?? '') ?? 0,
            ),
            overdue: overdue,
          );
        }

        final current = item['current_occurrence'] as _Json?;
        out.addAll([
          if (current != null && current['log'] == null)
            ?at(current['date'], overdue: current['state'] == 'overdue'),
          for (final d in item['catch_up_dates'] as List? ?? const [])
            ?at(d, overdue: true),
          ?at(item['next_occurrence']),
        ]);
      }
      return out;
    });
  }

  Future<List<Routine>> routines() async {
    // Managers see paused routines only when they ask for them.
    final active = await _get<Object>('/routine/list-routines/$_ws/', {
      'active': true,
      'page_size': 100,
    });
    final paused = await _get<Object>('/routine/list-routines/$_ws/', {
      'active': false,
      'page_size': 100,
    });
    return _parse(
      () => [
        for (final r in [..._rows(active), ..._rows(paused)]) _routine(r),
      ],
    );
  }

  Future<Routine> saveRoutine(Routine routine) async {
    final response = routine.id.isEmpty
        ? await _network.post<_Json>(
            '/routine/create-routine/$_ws/',
            data: _body(routine),
          )
        : await _network.put<_Json>(
            '/routine/update-routine/${_rid(routine)}/',
            data: _body(routine),
          );
    final body = accountPayload(response);
    return _parse(() => _routine(body));
  }

  Future<Routine> setRoutineActive(Routine routine, bool active) async {
    final body = accountPayload(
      await _network.put<_Json>(
        '/routine/update-routine/${_rid(routine)}/',
        data: {'active': active},
      ),
    );
    return _parse(() => _routine(body));
  }

  Future<void> deleteRoutine(Routine routine) async {
    accountPayload(
      await _network.delete<Object>(
        '/routine/delete-routine/${_rid(routine)}/',
      ),
    );
  }

  Future<RoutineLogs> routineLogs(Routine routine) async {
    final body = await _get<_Json>('/routine/logs-grid/${_rid(routine)}/');
    return _parse(
      () => RoutineLogs(
        [for (final d in body['dates'] as List) DateTime.parse(d as String)],
        [
          for (final row in (body['rows'] as List).cast<_Json>())
            (
              name: LiveAdminRepository._name(row['user'] as _Json),
              photo: (row['user'] as _Json)['photo'] as String?,
              cells: [
                for (final c in (row['cells'] as List).cast<_Json>())
                  c['logged'] != true
                      ? RoutineCell.missing
                      : c['status'] == 'reviewed'
                      ? RoutineCell.reviewed
                      : c['late'] == true
                      ? RoutineCell.late
                      : c['status'] == 'pending'
                      ? RoutineCell.waiting
                      : RoutineCell.logged,
              ],
            ),
        ],
      ),
    );
  }
}
