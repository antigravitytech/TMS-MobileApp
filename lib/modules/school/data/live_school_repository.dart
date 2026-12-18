part of 'school_repository.dart';

typedef _Json = Map<String, dynamic>;

/// The `/school` diary for a family workspace. Children are the app
/// members who aren't owners or admins; items link them by `child_id`.
class LiveSchoolRepository implements SchoolRepository {
  LiveSchoolRepository(this._network, {required this.workspace});

  final NetworkCallsRepository _network;
  final AccountWorkspace? workspace;

  /// Children from the last load, to name each item's child.
  Map<String, String> _names = const {};

  /// Diary type codes to API kinds, and back.
  static const kinds = {
    'hw': 'assignment',
    'test': 'test',
    'form': 'form',
    'pta': 'pta',
    'buy': 'supplies',
    'fees': 'fees',
    'event': 'event',
    'report': 'report',
  };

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
  Future<SchoolDiary> load(String workspaceId) async {
    final space = _family(workspaceId);
    final (items, members) = await (
      _network.get<Object?>(_path('school/list-items', space)),
      _network.get<Object?>(
        _path('workspace/list-members', space),
        queryParameters: {'status': 'active', 'page_size': 100},
      ),
    ).wait;
    requireAuthorizedResponses([items, members]);
    return _parse(() {
      final people = _rows(accountPayload(members));
      final children = <SchoolChild>[
        for (final m in people)
          if (m['role'] == 'member' && m['user'] is _Json)
            (
              name: _schoolPersonName(m['user'] as _Json),
              id: m['user']['id'] as String,
              photo: m['user']['photo'] as String?,
            ),
      ];
      final head = people
          .where((m) => m['role'] == 'owner')
          .map((m) => _schoolPersonName(m['user'] as _Json))
          .firstOrNull;
      final everyone = <SchoolChild>[
        for (final m in people)
          if (m['user'] is _Json)
            (
              name: _schoolPersonName(m['user'] as _Json),
              id: m['user']['id'] as String,
              photo: m['user']['photo'] as String?,
            ),
      ];
      _names = {for (final m in everyone) m.id!: m.name};
      final diary = [for (final i in _rows(accountPayload(items))) _item(i)];
      return SchoolDiary(
        items: diary,
        checks: [
          for (final i in diary)
            if (i.awaitingCheck && i.canCheck) i,
        ],
        children: children,
        head: head ?? space.name,
        members: everyone,
      );
    });
  }

  Future<SchoolItem> _action(
    String workspaceId,
    SchoolItem item,
    String action, [
    String note = '',
  ]) async {
    final space = _family(workspaceId);
    final body = accountPayload(
      await _network.post<_Json>(
        _path('school/item-action', space),
        data: {
          'id': item.id,
          'action': action,
          'note': note.trim().isEmpty ? null : note.trim(),
        },
      ),
    );
    return _parse(() => _item(body));
  }

  @override
  Future<SchoolItem> setDone(String workspaceId, SchoolItem item, bool done) =>
      _action(workspaceId, item, done ? 'done' : 'reopen');

  @override
  Future<SchoolItem> review(
    String workspaceId,
    SchoolItem item, {
    required bool approve,
    String note = '',
  }) => _action(workspaceId, item, approve ? 'check' : 'redo', note);

  @override
  Future<SchoolItem> add(String workspaceId, SchoolDraft draft) async {
    final space = _family(workspaceId);
    final d = draft.normalized();
    String? text(String value) => value.isEmpty ? null : value;
    final body = accountPayload(
      await _network.post<_Json>(
        _path('school/save-item', space),
        data: {
          'id': null,
          'kind': kinds[d.type] ?? 'assignment',
          'title': d.title,
          'child_id': d.child?.id,
          'subject': text(d.subject),
          'due': d.due?.toIso8601String().split('T').first,
          'time': d.time,
          'place': text(d.place),
          'amount': d.amount,
          'checker_id': d.checker?.id,
          'note': text(d.note),
        },
      ),
    );
    return _parse(() => _item(body));
  }

  SchoolItem _item(_Json item) => schoolItemFromJson(item, names: _names);

  static List<_Json> _rows(Object? body) => switch (body) {
    final List list => list.cast<_Json>(),
    final Map map => (map['items'] as List).cast<_Json>(),
    _ => throw const FormatException(),
  };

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

/// An API item as a diary row: grouped Overdue, This week or Later by
/// its due date, and showing the parent's feedback once returned.
SchoolItem schoolItemFromJson(
  Map<String, dynamic> i, {
  Map<String, String> names = const {},
}) {
  final status = i['status'] as String? ?? 'todo';
  final due = DateTime.tryParse(i['due'] as String? ?? '');
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final done = status == 'done' || status == 'checked';
  final child = switch (i['child']) {
    final _Json c => _schoolPersonName(c),
    final String id => names[id] ?? '',
    _ => '',
  };
  final feedback = i['feedback'] as String? ?? '';
  return SchoolItem(
    i['id'] as String,
    LiveSchoolRepository.kinds.entries
            .where((e) => e.value == i['kind'])
            .map((e) => e.key)
            .firstOrNull ??
        'hw',
    i['title'] as String,
    child,
    '',
    switch (due) {
      final d? when !done && d.isBefore(today) => 'od',
      final d? when d.difference(today).inDays >= 7 => 'later',
      _ => 'wk',
    },
    subject: i['subject'] as String? ?? '',
    note: status == 'redo' && feedback.isNotEmpty
        ? feedback
        : i['note'] as String? ?? '',
    done: done,
    check: switch (status) {
      'checked' => SchoolCheck.checked,
      'redo' => SchoolCheck.redo,
      _ => SchoolCheck.none,
    },
    due: due,
    childId: schoolItemChildId(i),
    keyed: false,
    canMarkDone: i['can_mark_done'] as bool? ?? false,
    canCheck: i['can_check'] as bool? ?? false,
    time: _schoolTime(i['time']),
    place: i['place'] as String? ?? '',
    amount: switch (i['amount']) {
      final num n => n,
      final String s => num.tryParse(s),
      _ => null,
    },
    checker: switch (i['checker']) {
      final _Json c => _schoolPersonName(c),
      final String id => names[id] ?? '',
      _ => '',
    },
  );
}

/// `HH:mm` from the API's `HH:mm[:ss]` time, or empty.
String _schoolTime(Object? value) {
  if (value is! String || value.length < 5) return '';
  return value.substring(0, 5);
}

String _schoolPersonName(_Json user) => [
  user['first_name'],
  user['last_name'],
].whereType<String>().where((s) => s.isNotEmpty).join(' ');

/// The school item's linked account. Names are display-only.
String? schoolItemChildId(Map<String, dynamic> item) => switch (item['child']) {
  final _Json child => child['id'] as String?,
  final String id => id,
  _ => null,
};
