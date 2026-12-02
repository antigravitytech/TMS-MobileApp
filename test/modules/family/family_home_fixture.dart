part of 'family_home_test.dart';

class _Transport implements NetworkCallsRepository {
  final writes = <(String, Map<String, dynamic>)>[];
  bool failNext = false;
  String role = 'owner', visitor = 'waiting', review = 'done', errand = 'open';
  int points = 35, paid = 0;
  String? shopping;

  String day(int offset) => DateTime.now()
      .add(Duration(days: offset))
      .toIso8601String()
      .split('T')
      .first;

  Map<String, dynamic> get space => {
    'modules': [
      {
        'key': 'chores',
        'items': [
          {'id': 'chore', 'title': 'Bins', 'due': day(-1), 'status': 'open'},
        ],
      },
      {
        'key': 'bills',
        'items': [
          {
            'id': 'bill',
            'title': 'Water',
            'amount': 50,
            'paid': paid,
            'due': day(-1),
          },
        ],
      },
      {
        'key': 'shopping',
        'items': [
          if (shopping != null) {'id': 'shopping', 'title': shopping},
        ],
      },
    ],
  };

  Map<String, dynamic> get family => {
    'brief': {'homework': review == 'done' ? 1 : 0},
    'visitor': {'id': 'visitor', 'name': 'Gate guest', 'state': visitor},
    'errands': [
      {
        'id': 'errand',
        'title': 'Pick up bread',
        'who': 'Mo',
        'issued': 2500,
        'spent': 1000,
        'state': errand,
      },
    ],
    'points': [
      {'user_id': 'child', 'points': points},
    ],
    'rewards': [
      {'id': 'reward', 'name': 'Ice cream', 'cost': 65},
    ],
  };

  Map<String, dynamic> get school => {
    'id': 'school',
    'title': 'Draw a river',
    'kind': 'assignment',
    'status': review,
    'can_check': true,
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
    final body = switch (path) {
      '/people/my-context/family/' => {'role': role},
      '/notification/get-unread-count/family/' => {'unread': 0},
      '/home/get-space/family/' => space,
      '/home/get-family/family/' => family,
      '/school/list-items/family/' => [
        school,
        {'id': 'trip', 'title': 'School trip', 'due': day(2), 'status': 'todo'},
      ],
      '/workspace/get-workspace/family/' => {
        'setup': {
          'members': [
            {'name': 'Mo', 'type': 'driver'},
          ],
        },
      },
      '/workspace/list-members/family/' => {
        'items': [
          {
            'role': 'member',
            'user': {'id': 'child', 'first_name': 'Jo', 'last_name': 'Fixture'},
          },
        ],
        'total_pages': 1,
      },
      _ => <String, dynamic>{},
    };
    return ApiResponse.success(body as T);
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
    final body = data as Map<String, dynamic>;
    writes.add((path, body));
    if (failNext) {
      failNext = false;
      return ApiResponse.error(
        'failed',
        failureType: NetworkFailureType.validation,
      );
    }
    switch (path) {
      case '/home/space-action/family/':
        if (body['action'] == 'pay') {
          paid += double.parse(body['amount'] as String).toInt();
        }
        if (body['module'] == 'shopping') {
          shopping = body['fields']['title'] as String;
        }
        return ApiResponse.success(space as T);
      case '/home/family-action/family/':
        switch (body['action']) {
          case 'visitor':
            visitor = body['decision'] as String;
          case 'change_received':
            errand = 'closed';
          case 'award_points':
            points += body['amount'] as int;
        }
        return ApiResponse.success(family as T);
      case '/school/item-action/family/':
        review = 'checked';
        return ApiResponse.success(school as T);
      case '/school/save-item/family/':
        return ApiResponse.success(school as T);
      case '/task/create-task/family/':
        return ApiResponse.success(
          [
                {
                  'id': 'task',
                  'title': body['title'],
                  'type': 'standalone',
                  'priority': 'medium',
                  'status': 'not_started',
                },
              ]
              as T,
        );
      default:
        throw StateError('Unexpected request $path');
    }
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
