part of 'committee_live_test.dart';

/// The Space API for meetings, action items and minutes, with the Poll,
/// members and daily-summary endpoints Committee Home also reads.
class _CommitteeTransport implements NetworkCallsRepository {
  final writes = <Map<String, dynamic>>[];
  final pollWrites = <(String, Object?)>[];
  final polls = <Map<String, dynamic>>[];
  bool failNext = false;

  final rows = <String, List<Map<String, dynamic>>>{
    'meetings': [
      {
        'id': 'next',
        'title': 'Review meeting',
        'date': '2090-01-01',
        'time': '17:00',
        'where': 'Parish hall',
        'lead': 'Ngozi',
        'note': 'Budget\nVenue',
      },
      {'id': 'last', 'title': 'Kick-off', 'date': '2020-01-01'},
    ],
    'actions': [],
    'minutes': [],
  };

  Map<String, dynamic> headline = {
    'title': 'Term ends',
    'date': '2090-01-01',
    'members': 6,
  };

  Map<String, dynamic> get space => {
    'kind': 'specials',
    'subtype': 'committee',
    'headline': headline,
    'modules': [
      for (final MapEntry(key: module, value: items) in rows.entries)
        {'key': module, 'items': items},
      {'key': 'decisions', 'type': 'poll', 'items': const []},
    ],
  };

  @override
  Future<ApiResponse<T>> get<T>(
    String path, {
    Object? data,
    Map<String, dynamic>? queryParameters,
    bool withToken = true,
    CancelToken? cancelToken,
    bool logResponse = false,
    ProgressCallback? onReceiveProgress,
  }) async {
    expectSync(withToken, isTrue);
    final Object payload = switch (path) {
      '/home/get-space/committee/' => space,
      '/notification/get-unread-count/committee/' => {'unread': 0},
      '/poll/list-polls/committee/' => {'items': polls, 'total_pages': 1},
      '/routine/list-summaries/committee/' => {
        'items': [
          for (var i = 0; i < 6; i++) {'user_id': 'u-$i', 'submitted': i < 3},
        ],
      },
      '/workspace/list-members/committee/' => {
        'items': [
          for (final (id, first) in [('u-chinwe', 'Chinwe'), ('u-jo', 'Jo')])
            {
              'id': 'm-$id',
              'user': {'id': id, 'first_name': first, 'last_name': 'Eze'},
              'status': 'active',
            },
        ],
        'total_pages': 1,
      },
      _ => <String, dynamic>{},
    };
    return ApiResponse.success(payload as T);
  }

  /// `/poll/`: create and vote, answering with the poll.
  ApiResponse<T> _pollAction<T>(String path, Object? data) {
    pollWrites.add((path, data));
    final body = data as Map<String, dynamic>;
    if (path == '/poll/create-poll/committee/') {
      final id = 'poll-${polls.length + 1}';
      polls.insert(0, {
        'id': id,
        'question': body['question'],
        'options': [
          for (final (i, label) in (body['options'] as List).indexed)
            {'id': '$id-$i', 'label': label, 'votes': 0},
        ],
        'multiple': body['multiple'],
        'closed': false,
        'my_votes': <String>[],
        'voters': 0,
        'audience': 6,
        'is_owner': true,
        'created_by': {'id': 'member', 'first_name': 'Fixture'},
      });
      return ApiResponse.success(polls.first as T);
    }
    final poll = polls.singleWhere(
      (p) => path == '/poll/vote-poll/${p['id']}/',
    );
    final picked = (body['option_ids'] as List).cast<String>();
    for (final option in (poll['options'] as List).cast<Map>()) {
      option['votes'] =
          (option['votes'] as int) + (picked.contains(option['id']) ? 1 : 0);
    }
    poll['voters'] = (poll['voters'] as int) + 1;
    poll['my_votes'] = picked;
    return ApiResponse.success(poll as T);
  }

  @override
  Future<ApiResponse<T>> post<T>(
    String path, {
    Object? data,
    Map<String, dynamic>? queryParameters,
    bool withToken = true,
    CancelToken? cancelToken,
    bool logResponse = false,
    ProgressCallback? onSendProgress,
    ProgressCallback? onReceiveProgress,
    ResponseType? responseType,
  }) async {
    expectSync(withToken, isTrue);
    if (path.startsWith('/poll/')) return _pollAction(path, data);
    expectSync(path, '/home/space-action/committee/');
    final body = data as Map<String, dynamic>;
    writes.add(body);
    if (failNext) {
      failNext = false;
      return ApiResponse.error(
        'Fixture validation failure',
        failureType: NetworkFailureType.validation,
      );
    }
    final list = rows[body['module']]!;
    switch (body['action']) {
      case 'add' when body['module'] == 'minutes':
        list.add({
          'id': 'minute-${writes.length}',
          'text': body['fields']['title'],
          'at': '2026-12-09T17:30:00Z',
          'read': 1,
          'of': 6,
        });
      case 'add':
        list.add({
          'id': 'item-${writes.length}',
          ...body['fields'] as Map<String, dynamic>,
          'status': 'open',
        });
      case 'status':
        list.firstWhere((row) => row['id'] == body['item'])['status'] =
            body['status'];
      case 'remove':
        list.removeWhere((row) => row['id'] == body['item']);
    }
    return ApiResponse.success(space as T);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
