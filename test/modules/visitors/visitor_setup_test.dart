import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sabi_pipu_tms/core/network/api_response.dart';
import 'package:sabi_pipu_tms/core/network/network_calls_repository.dart';
import 'package:sabi_pipu_tms/modules/authentication/domain/account.dart';
import 'package:sabi_pipu_tms/modules/visitors/application/visitor_setup_controller.dart';
import 'package:sabi_pipu_tms/modules/visitors/data/live_visitor_setup_repository.dart';
import 'package:sabi_pipu_tms/modules/visitors/data/mock_visitor_setup_repository.dart';
import 'package:sabi_pipu_tms/modules/visitors/domain/visit_pass.dart';
import 'package:sabi_pipu_tms/modules/visitors/domain/visitor_setup.dart';

void main() {
  test('desk and settings validation matches the server', () {
    const ok = DeskSetup(
      name: 'Finance',
      code: 'fin',
      receivers: [('u1', 'Ada')],
    );
    expect(deskSetupError(ok), isNull);
    expect(
      deskSetupError(
        const DeskSetup(name: 'F', code: 'FIN', receivers: [('u1', 'A')]),
      ),
      'visitors.setup.desk_name_error',
    );
    expect(
      deskSetupError(
        const DeskSetup(name: 'Finance', code: 'F1', receivers: [('u1', 'A')]),
      ),
      'visitors.setup.desk_code_error',
    );
    expect(
      deskSetupError(const DeskSetup(name: 'Finance', code: 'FIN')),
      'visitors.setup.desk_receiver_error',
    );
    expect(
      checkinSettingsError(
        const CheckinSettings(reasons: ['Meeting'], privacyUrl: 'example.com'),
      ),
      'visitors.setup.privacy_error',
    );
    expect(
      checkinSettingsError(const CheckinSettings()),
      'visitors.setup.reasons_error',
    );
  });

  test('the mock keeps one default desk and records admin actions', () async {
    final repo = MockVisitorSetupRepository(
      MockVisitorSetupStore(),
      scope: 'business',
      name: 'Acme',
      people: () async => const [('u1', 'Ada Obi'), ('u2', 'Tunde Bakare')],
    );
    expect((await repo.desks()).where((d) => d.isDefault), hasLength(1));
    await repo.saveDesk(
      const DeskSetup(
        name: 'Human resources',
        code: 'hr',
        receivers: [('u2', 'Tunde')],
        isDefault: true,
      ),
    );
    final desks = await repo.desks();
    expect(desks.where((d) => d.isDefault).single.code, 'HR');
    await expectLater(
      repo.saveDesk(
        const DeskSetup(name: 'Again', code: 'FIN', receivers: [('u1', 'A')]),
      ),
      throwsA(isA<VisitorRefused>()),
    );
    await expectLater(
      repo.deleteDesk(desks.firstWhere((d) => d.isDefault)),
      throwsA(isA<VisitorRefused>()),
    );

    final entry = (await repo.entryPoints()).single;
    await repo.regenerate(entry);
    final entries = await repo.entryPoints();
    expect(entries.where((e) => e.active), hasLength(1));
    expect(entries.firstWhere((e) => e.id == entry.id).active, isFalse);
    expect((await repo.auditLog(action: 'REGENERATE_QR')), hasLength(1));

    final tunde = (await repo.access()).firstWhere((p) => p.id == 'u2');
    await repo.setAccess(tunde, GuestRole.security);
    expect(
      (await repo.access()).firstWhere((p) => p.id == 'u2').role,
      GuestRole.security,
    );
  });

  group('live setup', () {
    late _Transport transport;
    late LiveVisitorSetupRepository repo;
    setUp(() {
      transport = _Transport();
      repo = LiveVisitorSetupRepository(
        transport,
        workspace: AccountWorkspace.fromJson({
          'id': 'ws',
          'name': 'Acme',
          'kind': 'business',
          'approval_status': 'approved',
        }),
      );
    });

    test('saves desks and settings with the documented bodies', () async {
      await repo.saveDesk(
        const DeskSetup(
          name: 'Finance',
          code: 'fin',
          receivers: [('u1', 'Ada')],
        ),
      );
      await repo.saveSettings(
        const CheckinSettings(
          reasons: ['Meeting'],
          hostScope: HostScope.admins,
        ),
      );
      await repo.regenerate(
        const EntryPoint(
          id: 'e1',
          slug: 'k7Qm2xRp',
          url: 'https://x/g/k7Qm2xRp',
        ),
      );
      expect(
        [for (final w in transport.writes) w.$1],
        [
          'PUT /visitor/save-desk/ws/',
          'PUT /guest-checkin/update-settings/ws/',
          'POST /guest-checkin/regenerate-entry-point/ws/e1/',
        ],
      );
      final desk = transport.writes[0].$2 as Map;
      expect(desk['code'], 'FIN');
      expect(desk['receiver_ids'], ['u1']);
      final settings = transport.writes[1].$2 as Map;
      expect(settings['host_scope'], 'owners_admins');
      expect(settings['privacy_policy_url'], isNull);
      expect(transport.writes[2].$2, {'confirmation': 'k7Qm2xRp'});
    });

    test('reads access roles and refusals in the server words', () async {
      final access = await repo.access();
      expect(access.map((a) => a.role), [GuestRole.full, GuestRole.reception]);
      await expectLater(
        repo.deleteDesk(const DeskSetup(id: 'd1', name: 'Front', code: 'GEN')),
        throwsA(
          isA<VisitorRefused>().having(
            (r) => r.detail,
            'detail',
            'Make another desk the default first.',
          ),
        ),
      );
    });
  });
}

class _Transport implements NetworkCallsRepository {
  final writes = <(String, Object?)>[];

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
    expect(path, '/guest-checkin/list-access/ws/');
    return ApiResponse<T>.success(
      {
            'items': [
              {
                'user': {'id': 'u1', 'first_name': 'Ada', 'last_name': 'Obi'},
                'effective_role': 'owner',
              },
              {
                'user': {'id': 'u2', 'first_name': 'Tunde', 'last_name': 'B'},
                'effective_role': 'reception',
              },
            ],
          }
          as T,
    );
  }

  ApiResponse<T> _ok<T>(String method, String path, Object? data) {
    writes.add(('$method $path', data));
    return ApiResponse<T>.success(null);
  }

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
  }) async => _ok('PUT', path, data);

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
  }) async => _ok('POST', path, data);

  @override
  Future<ApiResponse<T>> delete<T>(
    String path, {
    Object? data,
    Map<String, dynamic>? queryParameters,
    bool withToken = true,
    CancelToken? cancelToken,
    bool logResponse = false,
  }) async => ApiResponse<T>.error(
    'conflict',
    statusCode: 409,
    failureType: NetworkFailureType.conflict,
    response: Response(
      requestOptions: RequestOptions(path: path),
      statusCode: 409,
      data: {'detail': 'Make another desk the default first.'},
    ),
  );

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
