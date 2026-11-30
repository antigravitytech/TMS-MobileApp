import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sabi_pipu_tms/core/network/api_response.dart';
import 'package:sabi_pipu_tms/core/network/network_calls_repository.dart';
import 'package:sabi_pipu_tms/modules/admin/data/live_admin_repository.dart';
import 'package:sabi_pipu_tms/modules/admin/data/mock_admin_repository.dart';
import 'package:sabi_pipu_tms/modules/admin/domain/admin.dart';
import 'package:sabi_pipu_tms/modules/authentication/domain/account.dart';

MemberInvite _i(String email) => (
  firstName: '',
  lastName: '',
  email: email,
  jobTitle: '',
  role: MemberRole.member,
);

void main() {
  test('mock bulk invites skip bad and duplicate rows', () async {
    final repo = MockAdminRepository(MockAdminStore(), me: 'Chioma Okafor');
    final r = await repo.bulkInvite([
      _i('ada@acme.co'),
      _i('nope'),
      _i('tunde.bakare@acmegroup.com'),
      _i('ADA@acme.co'),
    ]);
    expect(r.invited, ['ada@acme.co']);
    expect([for (final s in r.skipped) s.row], [2, 3, 4]);
    expect(
      (await repo.members()).where((m) => m.email == 'ada@acme.co'),
      hasLength(1),
    );
  });

  test('mock CSV uploads check the columns and number the rows', () async {
    final repo = MockAdminRepository(MockAdminStore(), me: 'Chioma Okafor');
    final dir = await Directory.systemTemp.createTemp('csv');
    addTearDown(() => dir.delete(recursive: true));
    final file = File('${dir.path}/people.csv')
      ..writeAsStringSync(
        'Email,First Name,Last Name,Job Title,Role,Team,Reports To\n'
        'sam@acme.co,Sam,Bello,QA,member,,\n'
        'bad,,,,,,\n',
      );
    final r = await repo.uploadCsv(file.path, 'people.csv');
    expect(r.total, 2);
    expect(r.invited, ['sam@acme.co']);
    expect(r.skipped.single.row, 3);
    final wrong = File('${dir.path}/wrong.csv')
      ..writeAsStringSync('Name,Mail\nA,b\n');
    await expectLater(
      repo.uploadCsv(wrong.path, 'wrong.csv'),
      throwsA(isA<AccountFailure>()),
    );
    expect(
      String.fromCharCodes(await repo.csvTemplate()),
      startsWith('Email,First Name'),
    );
  });

  test('join requests need a verified email; the link toggles', () async {
    final repo = MockAdminRepository(MockAdminStore(), me: 'Chioma Okafor');
    final requests = await repo.joinRequests();
    final unverified = requests.firstWhere((r) => !r.verified);
    await expectLater(
      repo.answerJoinRequest(unverified, approve: true),
      throwsA(isA<AccountFailure>()),
    );
    final verified = requests.firstWhere((r) => r.verified);
    await repo.answerJoinRequest(verified, approve: true);
    expect(
      (await repo.members()).any((m) => m.email == verified.email),
      isTrue,
    );
    expect((await repo.signupLink()).enabled, isFalse);
    await expectLater(
      repo.regenerateSignupLink(),
      throwsA(isA<AccountFailure>()),
    );
    final on = await repo.setSignupLink(enabled: true);
    expect(on.url, contains('/join?token='));
  });

  test('live onboarding uses the documented routes', () async {
    final t = _Transport();
    final repo = LiveAdminRepository(
      t,
      workspace: AccountWorkspace.fromJson({
        'id': 'ws',
        'name': 'Acme',
        'kind': 'business',
        'approval_status': 'approved',
      }),
    );
    final requests = await repo.joinRequests();
    expect(requests.single.name, 'Bola Ade');
    await repo.answerJoinRequest(requests.single, approve: true);
    final result = await repo.bulkInvite([_i('ada@acme.co')]);
    expect(result.skipped.single.reason, 'Exists');
    final link = await repo.setSignupLink(enabled: true);
    expect(link.url, 'https://x/join?token=t');
    expect(t.writes, [
      'POST /workspace/approve-signup/ws/m9/',
      'POST /people/bulk-invite/ws/',
      'PUT /workspace/update-signup-settings/ws/',
    ]);
  });
}

class _Transport implements NetworkCallsRepository {
  final writes = <String>[];

  @override
  Future<ApiResponse<T>> get<T>(
    String path, {
    Object? data,
    Map<String, dynamic>? queryParameters,
    bool withToken = true,
    CancelToken? cancelToken,
    bool logResponse = false,
    void Function(int, int)? onReceiveProgress,
  }) async {
    expect(path, '/people/list-people/ws/');
    expect(queryParameters?['status'], 'pending');
    return ApiResponse<T>.success(
      {
            'items': [
              {
                'membership_id': 'm8',
                'first_name': 'Zara',
                'is_signup_request': false,
              },
              {
                'membership_id': 'm9',
                'first_name': 'Bola',
                'last_name': 'Ade',
                'email': 'bola@x.co',
                'is_signup_request': true,
                'is_verified': true,
              },
            ],
          }
          as T,
    );
  }

  Future<ApiResponse<T>> _w<T>(String method, String path) async {
    writes.add('$method $path');
    final Object body = path.contains('bulk-invite')
        ? {
            'invited': [],
            'skipped': [
              {'email': 'ada@acme.co', 'reason': 'Exists'},
            ],
          }
        : path.contains('signup-settings')
        ? {
            'enabled': true,
            'token': 't',
            'signup_url': 'https://x/join?token=t',
          }
        : {'id': 'm9'};
    return ApiResponse<T>.success(body as T);
  }

  @override
  Future<ApiResponse<T>> post<T>(
    String path, {
    Object? data,
    Map<String, dynamic>? queryParameters,
    bool withToken = true,
    CancelToken? cancelToken,
    bool logResponse = false,
    void Function(int, int)? onSendProgress,
    void Function(int, int)? onReceiveProgress,
    ResponseType? responseType,
  }) => _w('POST', path);

  @override
  Future<ApiResponse<T>> put<T>(
    String path, {
    Object? data,
    Map<String, dynamic>? queryParameters,
    bool withToken = true,
    CancelToken? cancelToken,
    bool logResponse = false,
    void Function(int, int)? onSendProgress,
    void Function(int, int)? onReceiveProgress,
  }) => _w('PUT', path);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
