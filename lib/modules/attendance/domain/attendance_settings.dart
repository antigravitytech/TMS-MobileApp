import 'dart:convert';

const weekdays = [
  'Monday',
  'Tuesday',
  'Wednesday',
  'Thursday',
  'Friday',
  'Saturday',
  'Sunday',
];

typedef AttendanceHoliday = ({
  String id,
  DateTime date,
  String name,
  String source,
  bool observed,
});

typedef AttendanceLocation = ({
  String id,
  String name,
  String address,
  int radius,
  bool area,
});

typedef AttendanceNetwork = ({String id, String name, List<String> ips});

/// A person picked in settings: their user id and name.
typedef AttendancePerson = ({String id, String name});

/// The workspace's clock-in rules. The server replaces the whole document
/// on save, so edits are made to a copy of what it sent and every field
/// this app doesn't show is kept.
class AttendanceSettings {
  AttendanceSettings(this.doc);
  final Map<String, dynamic> doc;

  Map<String, dynamic> get _schedule =>
      doc['schedule'] as Map<String, dynamic>? ?? {};
  Map<String, dynamic> get _lateness =>
      doc['lateness'] as Map<String, dynamic>? ?? {};

  bool get enabled => doc['enabled'] == true;
  bool get geofence => doc['geofence_enabled'] == true;
  bool get wifi => doc['wifi_enabled'] == true;

  /// Both checks must pass, rather than either one.
  bool get requireAll => doc['require'] == 'all';
  bool get canEdit => doc['can_edit'] != false;

  bool get flexible => _schedule['mode'] == 'flexible';
  String get start => _schedule['start'] as String? ?? '09:00';
  String get startUntil => _schedule['start_until'] as String? ?? start;
  String get end => _schedule['end'] as String? ?? '17:00';
  String get endUntil => _schedule['end_until'] as String? ?? end;
  int get graceMinutes => (_schedule['grace_minutes'] as num?)?.toInt() ?? 0;
  int get earlyMinutes => (_schedule['early_minutes'] as num?)?.toInt() ?? 0;
  String get absentAfter => _schedule['absent_after'] as String? ?? '12:00';
  Set<String> get days => {
    for (final d in _schedule['working_days'] as List? ?? const []) '$d',
  };

  bool get latenessAlerts => _lateness['enabled'] == true;
  int get maxLate => (_lateness['max_late'] as num?)?.toInt() ?? 5;
  bool get perWeek => _lateness['period'] == 'week';
  bool get notifyManager => _lateness['notify_line_manager'] != false;

  List<AttendanceLocation> get locations => [
    for (final l
        in (doc['locations'] as List? ?? const []).cast<Map<String, dynamic>>())
      (
        id: '${l['id']}',
        name: l['name'] as String? ?? '',
        address: l['address'] as String? ?? '',
        radius: (l['radius_m'] as num?)?.toInt() ?? 150,
        area: l['kind'] == 'polygon',
      ),
  ];

  List<AttendanceNetwork> get networks => [
    for (final n
        in (doc['networks'] as List? ?? const []).cast<Map<String, dynamic>>())
      (
        id: '${n['id']}',
        name: n['name'] as String? ?? '',
        ips: [for (final ip in n['ip_addresses'] as List? ?? const []) '$ip'],
      ),
  ];

  /// People who can clock in from anywhere, or skip it.
  List<AttendancePerson> get exempt => [
    for (final e in doc['exempt'] as List? ?? const [])
      if (e is Map)
        (
          id: '${e['id']}',
          name: [
            e['first_name'],
            e['last_name'],
          ].whereType<String>().where((s) => s.isNotEmpty).join(' '),
        )
      else
        (id: '$e', name: ''),
  ];

  /// Who else hears about lateness, by user id.
  List<String> get notifyIds => [
    for (final id in _lateness['notify_ids'] as List? ?? const []) '$id',
  ];

  AttendanceSettings setExempt(List<AttendancePerson> people) => set('exempt', [
    for (final p in people)
      {
        'id': p.id,
        'first_name': p.name.split(' ').first,
        'last_name': p.name.split(' ').skip(1).join(' '),
      },
  ]);

  List<AttendanceHoliday> get holidays => [
    for (final h
        in (doc['holidays'] as List? ?? const []).cast<Map<String, dynamic>>())
      (
        id: '${h['id']}',
        date: DateTime.tryParse(h['date'] as String? ?? '') ?? DateTime(2000),
        name: h['name'] as String? ?? '',
        source: h['source'] as String? ?? 'custom',
        observed: h['observed'] != false,
      ),
  ]..sort((a, b) => a.date.compareTo(b.date));

  /// A copy with [edit] applied to a deep copy of the document.
  AttendanceSettings change(void Function(Map<String, dynamic> doc) edit) {
    final copy = jsonDecode(jsonEncode(doc)) as Map<String, dynamic>;
    edit(copy);
    return AttendanceSettings(copy);
  }

  AttendanceSettings set(String key, Object? value) =>
      change((d) => d[key] = value);

  AttendanceSettings setSchedule(String key, Object? value) => change((d) {
    final s =
        (d['schedule'] as Map<String, dynamic>?) ??
        (d['schedule'] = <String, dynamic>{});
    s[key] = value;
    // Strict mode keeps one time for each window.
    if (s['mode'] == 'strict') {
      s['start_until'] = s['start'];
      s['end_until'] = s['end'];
    }
  });

  AttendanceSettings setLateness(String key, Object? value) => change((d) {
    final l =
        (d['lateness'] as Map<String, dynamic>?) ??
        (d['lateness'] = <String, dynamic>{});
    l[key] = value;
  });

  AttendanceSettings removeFrom(String list, String id) => change(
    (d) => d[list] = [
      for (final x
          in (d[list] as List? ?? const []).cast<Map<String, dynamic>>())
        if ('${x['id']}' != id) x,
    ],
  );

  /// Replaces the item with [item]'s id, or adds it.
  AttendanceSettings upsert(String list, Map<String, dynamic> item) => change((
    d,
  ) {
    final rows = (d[list] as List? ?? const []).cast<Map<String, dynamic>>();
    final at = rows.indexWhere((x) => '${x['id']}' == '${item['id']}');
    d[list] = at < 0
        ? [...rows, item]
        : [
            for (final (i, x) in rows.indexed) i == at ? {...x, ...item} : x,
          ];
  });

  AttendanceSettings addTo(String list, Map<String, dynamic> item) =>
      change((d) => d[list] = [...(d[list] as List? ?? const []), item]);

  AttendanceSettings updateIn(
    String list,
    String id,
    String key,
    Object? value,
  ) => change(
    (d) => d[list] = [
      for (final x
          in (d[list] as List? ?? const []).cast<Map<String, dynamic>>())
        '${x['id']}' == id ? {...x, key: value} : x,
    ],
  );

  /// The PUT body: the document without `exempt` and `can_edit`, plus the
  /// exempt people's ids.
  Map<String, dynamic> toRequest() {
    final body = jsonDecode(jsonEncode(doc)) as Map<String, dynamic>;
    final exempt = body.remove('exempt') as List? ?? const [];
    body.remove('can_edit');
    body['exempt_ids'] = [
      for (final e in exempt)
        if (e is Map) '${e['id'] ?? (e['user'] as Map?)?['id']}' else '$e',
    ];
    return body;
  }
}
