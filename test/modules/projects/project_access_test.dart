import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sabi_pipu_tms/core/config/environment.dart';
import 'package:sabi_pipu_tms/core/network/api_response.dart';
import 'package:sabi_pipu_tms/core/network/network_calls_repository.dart';
import 'package:sabi_pipu_tms/modules/authentication/domain/account.dart';
import 'package:sabi_pipu_tms/modules/projects/application/project_access_controller.dart';
import 'package:sabi_pipu_tms/modules/projects/data/project_access_repository.dart';

/// Answers `get-project` with one open invite and records every write.
class _Transport implements NetworkCallsRepository {
  final writes = <(String, Object?)>[];
  var refuse = false;

  ApiResponse<T> _wrote<T>(String verb, String path, Object? data) {
    writes.add(('$verb $path', data));
    if (refuse) {
      return ApiResponse<T>.error(
        'refused',
        failureType: NetworkFailureType.forbidden,
      );
    }
    return ApiResponse<T>.success(
      <String, dynamic>{'invite_url': 'https://app.example.test/i/abc'} as T,
    );
  }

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
    expect(path, '/project/get-project/p1/');
    return ApiResponse<T>.success(
      <String, dynamic>{
            'id': 'p1',
            'invites': [
              {
                'id': 'i1',
                'email': 'ada@example.test',
                'role': 'reviewer',
                'expires_at': '2026-12-20T09:00:00Z',
              },
            ],
          }
          as T,
    );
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
  }) async => _wrote('post', path, data);

  @override
  Future<ApiResponse<T>> delete<T>(
    String path, {
    Object? data,
    Map<String, dynamic>? queryParameters,
    bool withToken = true,
    CancelToken? cancelToken,
    bool logResponse = false,
  }) async => _wrote('delete', path, data);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  late _Transport transport;
  late ProviderContainer c;

  setUp(() {
    transport = _Transport();
    c = ProviderContainer.test(
      overrides: [
        environmentProvider.overrideWithValue(
          const AppEnvironment(source: DataSource.live),
        ),
        networkCallsRepositoryProvider.overrideWithValue(transport),
      ],
    );
  });

  test('invites load, send, resend and cancel as the web does', () async {
    final sub = c.listen(projectInvitesProvider('p1'), (_, _) {});
    addTearDown(sub.close);
    final invites = await c.read(projectInvitesProvider('p1').future);
    expect(invites.single.email, 'ada@example.test');
    expect(invites.single.role, 'reviewer');
    expect(invites.single.expiresAt, isNotNull);

    final notifier = c.read(projectInvitesProvider('p1').notifier);
    await expectLater(
      notifier.invite('not an email', 'member'),
      throwsFormatException,
    );
    expect(transport.writes, isEmpty);
    final link = await notifier.invite(' Jo@Example.test ', 'viewer');
    expect(link, 'https://app.example.test/i/abc');
    // Sending reloads the list.
    await c.read(projectInvitesProvider('p1').future);
    expect(await notifier.resend(invites.single), link);
    await notifier.cancel(invites.single);
    expect(c.read(projectInvitesProvider('p1')).requireValue, isEmpty);
    await c.read(deleteProjectProvider)('p1');

    expect(
      [for (final w in transport.writes) w.$1],
      [
        'post /project/invite-to-project/p1/',
        'post /project/resend-project-invite/p1/i1/',
        'delete /project/cancel-project-invite/p1/i1/',
        'delete /project/delete-project/p1/',
      ],
    );
    expect(transport.writes.first.$2, {
      'email': 'jo@example.test',
      'role': 'viewer',
    });
  });

  test('a refused cancel puts the invite back', () async {
    final sub = c.listen(projectInvitesProvider('p1'), (_, _) {});
    addTearDown(sub.close);
    final [invite] = await c.read(projectInvitesProvider('p1').future);
    transport.refuse = true;
    await expectLater(
      c.read(projectInvitesProvider('p1').notifier).cancel(invite),
      throwsA(isA<AccountFailure>()),
    );
    expect(c.read(projectInvitesProvider('p1')).requireValue, [invite]);
  });

  test('the preview never calls the network', () async {
    final preview = ProviderContainer.test(
      overrides: [
        networkCallsRepositoryProvider.overrideWith(
          (_) => fail('Mock contacted network'),
        ),
      ],
    );
    expect(
      preview.read(projectAccessRepositoryProvider),
      isA<MockProjectAccess>(),
    );
  });
}
