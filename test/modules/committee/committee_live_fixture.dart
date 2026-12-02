part of 'committee_live_test.dart';

class _CommitteeTransport implements NetworkCallsRepository {
  final writes = <Map<String, dynamic>>[];
  bool failNext = false;
  String? question;
  List<String> options = [];
  int? vote;
  int otherVotes = 0;

  final rows = <String, List<Map<String, dynamic>>>{
    'meetings': [
      {
        'id': 'next',
        'title': 'Review meeting',
        'date': '2090-01-01',
        'time': '17:00',
      },
    ],
    'actions': [],
    'minutes': [],
  };

  Map<String, dynamic> get space => {
    'modules': [
      for (final MapEntry(key: module, value: items) in rows.entries)
        {'key': module, 'items': items},
      {
        'key': 'decisions',
        'question': question,
        'voted': vote,
        'options': [
          for (final (index, option) in options.indexed)
            {
              'label': option,
              'votes': (index == 0 ? otherVotes : 0) + (vote == index ? 1 : 0),
            },
        ],
      },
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
    expect(withToken, isTrue);
    final payload = switch (path) {
      '/home/get-space/committee/' => space,
      '/notification/get-unread-count/committee/' => {'unread': 0},
      _ => <String, dynamic>{},
    };
    return ApiResponse.success(payload as T);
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
    expect(path, '/home/space-action/committee/');
    expect(withToken, isTrue);
    final body = data as Map<String, dynamic>;
    writes.add(body);
    if (failNext) {
      failNext = false;
      return ApiResponse.error(
        'Fixture validation failure',
        failureType: NetworkFailureType.validation,
      );
    }
    if (body['module'] == 'decisions') {
      if (body['action'] == 'vote') {
        vote = body['option'] as int;
      } else {
        final fields = body['fields'] as Map<String, dynamic>;
        question = fields['title'] as String;
        options = (fields['options'] as String).split(', ');
      }
      return ApiResponse.success(space as T);
    }
    if (body['module'] == 'minutes') {
      rows['minutes']!.add({
        'id': 'minute-${writes.length}',
        'text': body['fields']['title'],
        'at': '2026-12-09T17:30:00Z',
        'read': 1,
        'of': 4,
      });
      return ApiResponse.success(space as T);
    }
    final list = rows[body['module']]!;
    switch (body['action']) {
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
