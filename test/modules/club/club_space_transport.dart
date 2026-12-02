part of 'live_club_sessions_test.dart';

class _SpaceTransport implements NetworkCallsRepository {
  bool failNext = false;
  bool losePaymentResponse = false;
  final writes = <Map<String, dynamic>>[];
  final sessions = <Map<String, dynamic>>[
    {
      'id': 'next',
      'title': 'Future training',
      'date': '2090-01-01',
      'time': '07:00',
      'status': 'open',
    },
  ];
  final fees = <Map<String, dynamic>>[];
  final notices = <Map<String, dynamic>>[];
  final attendance = <Map<String, dynamic>>[];

  Map<String, dynamic> get space => {
    'modules': [
      {'key': 'sessions', 'items': sessions},
      {'key': 'fees', 'items': fees},
      {'key': 'notices', 'items': notices},
      {'key': 'attendance', 'items': attendance},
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
    final payload = switch (path) {
      '/home/get-space/club/' => space,
      '/notification/get-unread-count/club/' => {'unread': 0},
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
    expectSync(path, '/home/space-action/club/');
    expectSync(withToken, isTrue);
    final body = data as Map<String, dynamic>;
    writes.add(body);
    if (failNext) {
      failNext = false;
      return ApiResponse.error(
        'Fixture validation error',
        failureType: NetworkFailureType.validation,
      );
    }
    if (body['module'] == 'notices') {
      expectSync(body['action'], 'add');
      notices.add({
        'id': 'item-${writes.length}',
        'text': (body['fields'] as Map)['title'],
        'at': DateTime.utc(2026, 11, 27, 10, writes.length).toIso8601String(),
        if (notices.isEmpty) ...{'read': 0, 'of': 4},
      });
      return ApiResponse.success(space as T);
    }
    if (body['module'] == 'attendance') {
      switch (body['action']) {
        case 'add':
          attendance.add({
            'id': 'attendee-${writes.length}',
            'name': (body['fields'] as Map)['title'],
            'status': 'invited',
          });
        case 'status':
          attendance.singleWhere((row) => row['id'] == body['item'])['status'] =
              body['status'];
      }
      return ApiResponse.success(space as T);
    }
    final rows = body['module'] == 'fees' ? fees : sessions;
    switch (body['action']) {
      case 'add':
        rows.add({
          'id': 'item-${writes.length}',
          ...body['fields'] as Map<String, dynamic>,
          'status': 'open',
        });
      case 'status':
        sessions.firstWhere(
          (session) => session['id'] == body['item'],
        )['status'] = body['status'];
      case 'remove':
        sessions.removeWhere((session) => session['id'] == body['item']);
      case 'pay':
        final fee = fees.singleWhere((row) => row['id'] == body['item']);
        final paid = num.tryParse('${fee['paid']}') ?? 0;
        fee['paid'] = (paid + num.parse(body['amount'] as String))
            .toStringAsFixed(2);
        if (losePaymentResponse) {
          losePaymentResponse = false;
          return ApiResponse.error(
            'Fixture lost payment response',
            failureType: NetworkFailureType.timeout,
          );
        }
    }
    return ApiResponse.success(space as T);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
