import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sabi_pipu_tms/core/network/api_response.dart';
import 'package:sabi_pipu_tms/core/network/network_calls_repository.dart';
import 'package:sabi_pipu_tms/modules/authentication/data/auth_repository.dart';
import 'package:sabi_pipu_tms/modules/authentication/domain/account.dart';

final estateWorkspace = AccountWorkspace.fromJson({
  'id': 'estate',
  'kind': 'specials',
  'subtype': 'estate',
  'name': 'Fixture estate',
  'approval_status': 'approved',
});

const estateMember = Account(
  id: 'resident',
  email: 'estate@example.test',
  firstName: 'Fixture',
  lastName: 'Resident',
  verified: true,
);

class EstateAuth extends MockAuthRepository {
  const EstateAuth();

  @override
  Future<Account?> restore() async => estateMember;
}

String estateDay(DateTime day) =>
    '${day.year.toString().padLeft(4, '0')}-'
    '${day.month.toString().padLeft(2, '0')}-'
    '${day.day.toString().padLeft(2, '0')}';

/// The Space API for levies, issues and notices, with the Poll, Visitor,
/// members and daily-summary endpoints Estate Home also reads.
class EstateTransport implements NetworkCallsRepository {
  final writes = <Map<String, dynamic>>[];
  final levies = <Map<String, dynamic>>[];
  final issues = <Map<String, dynamic>>[];
  final notices = <Map<String, dynamic>>[];
  final polls = <Map<String, dynamic>>[];
  final passes = <Map<String, dynamic>>[];
  final summaries = <Map<String, dynamic>>[];
  Map<String, dynamic> headline = {
    'title': 'Fixture estate',
    'date': null,
    'members': 2,
  };

  Map<String, dynamic> get space => {
    'headline': headline,
    'modules': [
      {'key': 'levies', 'type': 'money', 'target': '600.00', 'items': levies},
      {'key': 'issues', 'type': 'checklist', 'items': issues},
      {'key': 'notices', 'type': 'notices', 'items': notices},
      {'key': 'poll', 'type': 'poll', 'items': const [], 'options': const []},
    ],
  };

  void addPass(String guest, DateTime day, String status) => passes.add({
    'id': 'pass-${passes.length}',
    'code': 'EST-${passes.length}',
    'guest_name': guest,
    'party_size': 1,
    'purpose': '',
    'desk': {'id': 'desk-est', 'name': 'Estate office', 'code': 'EST'},
    'host': {'id': 'resident', 'first_name': 'Fixture', 'last_name': 'R'},
    'valid_on': estateDay(day),
    'status': status,
    'arrived_at': null,
    'can_answer': true,
    'can_desk': false,
  });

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
    if (path == '/visitor/list-passes/estate/' &&
        queryParameters?['scope'] == 'desk') {
      return ApiResponse.error(
        'Only the front desk sees every guest.',
        statusCode: 403,
        failureType: NetworkFailureType.forbidden,
        response: Response(
          requestOptions: RequestOptions(),
          statusCode: 403,
          data: {'detail': 'Only the front desk sees every guest.'},
        ),
      );
    }
    final Object payload = switch (path) {
      '/home/get-space/estate/' => space,
      '/notification/get-unread-count/estate/' => {'unread': 0},
      '/poll/list-polls/estate/' => {'items': polls, 'total_pages': 1},
      '/routine/list-summaries/estate/' => {'items': summaries},
      '/visitor/list-passes/estate/' => passes,
      '/visitor/list-desks/estate/' => [
        {
          'id': 'desk-est',
          'name': 'Estate office',
          'code': 'EST',
          'is_default': true,
        },
      ],
      '/workspace/list-members/estate/' => {
        'items': [
          for (final (id, first) in [('u-ada', 'Ada'), ('u-tunde', 'Tunde')])
            {
              'id': 'm-$id',
              'user': {'id': id, 'first_name': first, 'last_name': 'Obi'},
              'status': 'active',
              if (id == 'u-ada') 'job_title': 'House 5',
            },
        ],
        'total_pages': 1,
      },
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
    expectSync(path, '/home/space-action/estate/');
    final request = data as Map<String, dynamic>;
    writes.add(request);
    final fields = request['fields'] as Map<String, dynamic>?;
    final list = switch (request['module']) {
      'levies' => levies,
      'issues' => issues,
      'notices' => notices,
      _ => throw StateError('Unexpected module ${request['module']}'),
    };
    switch (request['action']) {
      case 'add':
        list.add({
          'id': '${request['module']}-${writes.length}',
          if (request['module'] == 'levies') 'paid': '0.00',
          if (request['module'] == 'issues') 'status': 'open',
          ...fields!,
          'member_id': ?fields['member'],
        });
      case 'pay':
        final row = list.singleWhere((r) => r['id'] == request['item']);
        row['paid'] =
            (num.parse(row['paid'] as String) +
                    num.parse(request['amount'] as String))
                .toStringAsFixed(2);
      case 'status':
        list.singleWhere((r) => r['id'] == request['item'])['status'] =
            request['status'];
      case 'remove':
        list.removeWhere((r) => r['id'] == request['item']);
    }
    return ApiResponse.success(space as T);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
