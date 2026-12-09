import 'package:dio/dio.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sabi_pipu_tms/app/tms_app.dart';
import 'package:sabi_pipu_tms/core/config/environment.dart';
import 'package:sabi_pipu_tms/core/network/api_response.dart';
import 'package:sabi_pipu_tms/core/network/network_calls_repository.dart';
import 'package:sabi_pipu_tms/modules/authentication/application/account_session.dart';
import 'package:sabi_pipu_tms/modules/authentication/data/auth_repository.dart';
import 'package:sabi_pipu_tms/modules/authentication/domain/account.dart';
import 'package:sabi_pipu_tms/modules/authentication/presentation/splash_screen.dart';
import 'package:sabi_pipu_tms/modules/estate/application/estate_gate.dart';
import 'package:sabi_pipu_tms/modules/visitors/domain/visit_pass.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/english_catalog.dart';

final _estate = AccountWorkspace.fromJson({
  'id': 'estate',
  'kind': 'specials',
  'subtype': 'estate',
  'name': 'Fixture estate',
  'approval_status': 'approved',
});
const _member = Account(
  id: 'u-resident',
  email: 'gate@example.test',
  firstName: 'Fixture',
  lastName: 'Member',
  verified: true,
);

class _FixtureAuth extends MockAuthRepository {
  const _FixtureAuth();

  @override
  Future<Account?> restore() async => _member;
}

String _today() {
  final now = DateTime.now();
  return DateFormat(
    'yyyy-MM-dd',
  ).format(DateTime(now.year, now.month, now.day));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late EnglishCatalog catalog;
  final provider = estateGateProvider(_estate.id);

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await EasyLocalization.ensureInitialized();
    catalog = await EnglishCatalog.preload();
  });

  (ProviderContainer, _GateTransport) open({required bool frontDesk}) {
    final transport = _GateTransport(frontDesk: frontDesk);
    final container = ProviderContainer.test(
      overrides: [
        environmentProvider.overrideWithValue(
          const AppEnvironment(source: DataSource.live),
        ),
        authRepositoryProvider.overrideWithValue(const _FixtureAuth()),
        accountWorkspacesProvider.overrideWith((_) async => [_estate]),
        networkCallsRepositoryProvider.overrideWithValue(transport),
      ],
    );
    container.read(accountSessionProvider.notifier).update(_member);
    return (container, transport);
  }

  Future<EstateGate> ready(ProviderContainer container) async {
    container.listen(accountWorkspacesProvider, (_, _) {});
    await container.read(accountWorkspacesProvider.future);
    container.listen(provider, (_, _) {});
    await container.read(provider.future);
    return container.read(provider.notifier);
  }

  test(
    'a resident invites to a block, cannot work the gate and answers',
    () async {
      final (container, transport) = open(frontDesk: false);
      final gate = await ready(container);
      expect(container.read(provider).requireValue.desk, isFalse);
      expect(container.read(provider).requireValue.desks.map((d) => d.code), [
        'EST',
        'BLA',
      ]);

      await expectLater(
        gate.invite(
          name: ' J ',
          day: DateTime.now(),
          purpose: '',
          deskId: 'desk-bla',
        ),
        throwsA(GatePassInputError.name),
      );
      final pass = await gate.invite(
        name: ' John Okafor ',
        day: DateTime.now(),
        purpose: 'Plumber',
        deskId: 'desk-bla',
        partySize: 2,
      );
      expect(transport.lastPost, {
        'guest_name': 'John Okafor',
        'party_size': 2,
        'purpose': 'Plumber',
        'desk_id': 'desk-bla',
        'valid_on': _today(),
        'arrived': false,
      });
      expect(pass.code, startsWith('BLA-'));
      expect(pass.status, 'expected');

      await expectLater(
        gate.walkIn(name: 'Walk In', purpose: '', deskId: null),
        throwsA(
          isA<VisitorRefused>().having(
            (e) => e.detail,
            'detail',
            'Only the front desk can let walk-ins in.',
          ),
        ),
      );
      await expectLater(gate.find(pass.code), throwsA(isA<VisitorRefused>()));

      // The gate desk marks the guest arrived; the resident is asked.
      transport.passes.single['status'] = 'waiting';
      final waiting = await container.refresh(provider.future);
      expect(waiting.passes.single.needsAnswer, isTrue);
      await gate.answer(waiting.passes.single, GuestAnswer.hold);
      expect(transport.lastPost, {'action': 'hold', 'minutes': 10});
      expect(
        container.read(provider).requireValue.passes.single.status,
        'on_hold',
      );
    },
  );

  test(
    'the gate desk finds a code, admits through to inside and out',
    () async {
      final (container, transport) = open(frontDesk: true);
      transport.add('EST-4K7Q', 'Ada Bello', 'expected');
      final gate = await ready(container);
      expect(container.read(provider).requireValue.desk, isTrue);

      await expectLater(
        gate.find('nope'),
        throwsA(
          isA<VisitorRefused>().having(
            (e) => e.detail,
            'detail',
            'No pass with that code. Check it with the guest.',
          ),
        ),
      );
      var pass = await gate.find(' est4k7q ');
      expect(pass.guest, 'Ada Bello');
      pass = await gate.act(pass, PassAction.arrive);
      expect(pass.status, 'waiting');
      await expectLater(gate.act(pass, PassAction.leave), completes);
      pass = transport.pass('EST-4K7Q');
      expect(pass.status, 'left');

      final walkIn = await gate.walkIn(
        name: 'Courier',
        purpose: 'Parcel',
        deskId: 'desk-est',
      );
      expect(walkIn.status, 'waiting');
      expect(transport.lastPost?['arrived'], isTrue);
      await gate.act(walkIn, PassAction.inside);
      expect(transport.pass(walkIn.code).status, 'inside');
      expect(
        container.read(provider).requireValue.passes.map((p) => p.status),
        containsAll(['left', 'inside']),
      );
    },
  );

  testWidgets('the gate desk looks up a code and records the arrival', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final (container, transport) = open(frontDesk: true);
    transport.add('EST-4K7Q', 'Ada Bello', 'expected');
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: TmsApp(assetLoader: catalog),
      ),
    );
    await tester.pump();
    final splash = find.byType(SplashScreen);
    for (var i = 0; i < 20 && splash.evaluate().isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    Future<void> tap(Finder finder) async {
      await tester.ensureVisible(finder);
      await tester.tap(finder);
      await tester.pumpAndSettle();
    }

    await tap(splash);
    await tap(find.text('Gate passes'));
    expect(find.text('Today at the gate'), findsOneWidget);
    expect(find.text('Ada Bello'), findsOneWidget);
    await tap(find.text('Find a code'));
    await tester.enterText(find.byType(TextField).last, 'est-4k7q');
    await tap(find.widgetWithText(FilledButton, 'Find pass'));
    await tap(find.widgetWithText(TextButton, 'Arrived').last);
    expect(transport.pass('EST-4K7Q').status, 'waiting');
    expect(find.text('At the gate'), findsWidgets);
    await tester.pumpWidget(const SizedBox());
    container.dispose();
    await tester.pump(const Duration(seconds: 10));
  });
}

class _GateTransport implements NetworkCallsRepository {
  _GateTransport({required this.frontDesk});

  final bool frontDesk;
  final passes = <Map<String, dynamic>>[];
  Map<String, dynamic>? lastPost;
  var _next = 0;

  void add(String code, String guest, String status) => passes.add({
    'id': 'pass-${_next++}',
    'code': code,
    'guest_name': guest,
    'party_size': 1,
    'purpose': '',
    'desk': {'id': 'desk-est', 'name': 'Estate office', 'code': 'EST'},
    'host': {
      'id': 'u-resident',
      'first_name': 'Fixture',
      'last_name': 'Member',
    },
    'valid_on': _today(),
    'status': status,
    'arrived_at': null,
  });

  VisitPass pass(String code) {
    final p = passes.singleWhere((p) => p['code'] == code);
    return VisitPass(
      id: p['id'] as String,
      code: code,
      guest: p['guest_name'] as String,
      validOn: DateTime.parse(p['valid_on'] as String),
      status: p['status'] as String,
    );
  }

  Map<String, dynamic> _view(Map<String, dynamic> p) => {
    ...p,
    'can_answer': true,
    'can_desk': frontDesk,
  };

  ApiResponse<T> _refuse<T>(int status, String detail) => ApiResponse<T>.error(
    detail,
    statusCode: status,
    failureType: NetworkFailureType.fromStatusCode(status),
    response: Response(
      requestOptions: RequestOptions(),
      statusCode: status,
      data: {'detail': detail},
    ),
  );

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
    if (path == '/visitor/list-desks/estate/') {
      return ApiResponse.success(
        [
              {
                'id': 'desk-est',
                'name': 'Estate office',
                'code': 'EST',
                'is_default': true,
              },
              {
                'id': 'desk-bla',
                'name': 'Block A residents',
                'code': 'BLA',
                'is_default': false,
              },
            ]
            as T,
      );
    }
    if (path == '/visitor/list-passes/estate/') {
      if (queryParameters?['scope'] == 'desk' && !frontDesk) {
        return _refuse(403, 'Only the front desk sees every guest.');
      }
      return ApiResponse.success([for (final p in passes) _view(p)] as T);
    }
    if (path == '/visitor/find-pass/estate/') {
      if (!frontDesk) {
        return _refuse(403, 'Only the front desk can look up codes.');
      }
      final raw = (queryParameters!['code'] as String)
          .replaceAll('-', '')
          .toUpperCase();
      final match = passes
          .where((p) => (p['code'] as String).replaceAll('-', '') == raw)
          .firstOrNull;
      return match == null
          ? _refuse(404, 'No pass with that code. Check it with the guest.')
          : ApiResponse.success(_view(match) as T);
    }
    final payload = switch (path) {
      '/home/get-space/estate/' => {
        'modules': [
          {'key': 'levies', 'items': []},
          {'key': 'issues', 'items': []},
          {'key': 'notices', 'items': []},
        ],
      },
      '/notification/get-unread-count/estate/' => {'unread': 0},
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
    final request = Map<String, dynamic>.from(data as Map);
    lastPost = request;
    if (path == '/visitor/create-pass/estate/') {
      if (request['arrived'] == true && !frontDesk) {
        return _refuse(403, 'Only the front desk can let walk-ins in.');
      }
      final desk = request['desk_id'] == 'desk-bla' ? 'BLA' : 'EST';
      add(
        '$desk-${7000 + _next}',
        request['guest_name'] as String,
        request['arrived'] == true ? 'waiting' : 'expected',
      );
      passes.last['party_size'] = request['party_size'];
      return ApiResponse.success(_view(passes.last) as T);
    }
    final id = path.split('/').where((s) => s.isNotEmpty).last;
    final p = passes.singleWhere((p) => p['id'] == id);
    final status = p['status'] as String;
    final next = switch (request['action']) {
      'arrive' when status == 'expected' => 'waiting',
      'admit' => 'admitted',
      'hold' => 'on_hold',
      'decline' => 'declined',
      'inside' when status != 'expected' => 'inside',
      'leave' => 'left',
      'cancel' => 'cancelled',
      _ => null,
    };
    if (next == null) return _refuse(409, 'The guest hasn’t arrived yet.');
    p['status'] = next;
    return ApiResponse.success(_view(p) as T);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
