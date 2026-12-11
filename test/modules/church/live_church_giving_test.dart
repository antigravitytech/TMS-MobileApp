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
import 'package:sabi_pipu_tms/modules/church/application/church_services.dart';
import 'package:sabi_pipu_tms/modules/church/data/church_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/english_catalog.dart';

final _church = AccountWorkspace.fromJson({
  'id': 'church',
  'kind': 'specials',
  'subtype': 'church',
  'name': 'Fixture chapel',
  'approval_status': 'approved',
});
const _member = Account(
  id: 'u-me',
  email: 'church@example.test',
  firstName: 'Fixture',
  lastName: 'Member',
  verified: true,
);

class _FixtureAuth extends MockAuthRepository {
  const _FixtureAuth();

  @override
  Future<Account?> restore() async => _member;
}

String _day(int offset) {
  final now = DateTime.now();
  final d = DateTime(now.year, now.month, now.day + offset);
  return '${d.year}-${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late EnglishCatalog catalog;
  final provider = churchServicesProvider(_church.id);

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await EasyLocalization.ensureInitialized();
    catalog = await EnglishCatalog.preload();
  });

  (ProviderContainer, _GivingTransport) open({required bool manager}) {
    final transport = _GivingTransport(manager: manager);
    final container = ProviderContainer.test(
      overrides: [
        environmentProvider.overrideWithValue(
          const AppEnvironment(source: DataSource.live),
        ),
        authRepositoryProvider.overrideWithValue(const _FixtureAuth()),
        accountWorkspacesProvider.overrideWith((_) async => [_church]),
        networkCallsRepositoryProvider.overrideWithValue(transport),
      ],
    );
    container.read(accountSessionProvider.notifier).update(_member);
    return (container, transport);
  }

  Future<ChurchSpace> ready(ProviderContainer container) async {
    container.listen(accountWorkspacesProvider, (_, _) {});
    await container.read(accountWorkspacesProvider.future);
    container.listen(provider, (_, _) {});
    await container.read(provider.future);
    return container.read(provider.notifier);
  }

  ChurchSnapshot snap(ProviderContainer c) =>
      c.read(provider).requireValue.snapshot;

  test('parses funds, gifts and pledges and totals giving by kind', () async {
    final (container, _) = open(manager: true);
    await ready(container);
    final s = snap(container);
    expect(s.funds.map((f) => (f.name, f.kind, f.builtin)), [
      ('Tithes', 'tithe', true),
      ('Offerings', 'offering', true),
      ('Building fund', 'project', false),
    ]);
    expect(s.funds.last.target, 500000000);
    expect(s.gifts.first.amount, 1500050);
    final tithes = s.funds.first.toRecord(s.gifts);
    expect(tithes.fields['kind'], 'tithes');
    expect(tithes.paid, 1500050);
    expect(s.pledges.single.outstanding, 7000000);
  });

  test('a manager records gifts and manages funds and pledges', () async {
    final (container, transport) = open(manager: true);
    final space = await ready(container);

    await expectLater(
      space.recordGift(fundId: 'fund-off', amount: '', method: 'cash'),
      throwsA(ChurchInputError.amount),
    );
    await expectLater(
      space.recordGift(fundId: 'gone', amount: '10', method: 'cash'),
      throwsA(ChurchInputError.fund),
    );
    await space.recordGift(
      fundId: 'fund-off',
      amount: '2500.50',
      method: 'transfer',
      giver: 'Ada Bello',
    );
    expect(transport.last, {
      'action': 'record_giving',
      'giving': {
        'fund_id': 'fund-off',
        'amount': 2500.5,
        'method': 'transfer',
        'date': _day(0),
        'name': 'Ada Bello',
      },
    });
    await space.recordGift(fundId: 'fund-off', amount: '1000', method: 'pos');
    expect(transport.last?['giving'], isNot(contains('name')));
    expect((transport.last?['giving'] as Map)['amount'], 1000);

    await space.saveFund(name: ' Welfare ', target: '20000');
    expect(transport.last, {
      'action': 'save_fund',
      'name': 'Welfare',
      'kind': 'project',
      'target': 20000,
    });
    final tithes = snap(container).funds.first;
    await space.saveFund(existing: tithes, name: 'Tithes', target: '');
    expect(transport.last, {
      'action': 'save_fund',
      'id': 'fund-tithe',
      'name': 'Tithes',
      'kind': 'tithe',
    });
    await expectLater(
      space.deleteFund(tithes),
      throwsA(ChurchInputError.builtinFund),
    );
    final building = snap(
      container,
    ).funds.singleWhere((f) => f.id == 'fund-build');
    transport.funds.singleWhere((f) => f['id'] == 'fund-build')['name'] =
        'New building';
    await expectLater(
      space.deleteFund(building),
      throwsA(ChurchInputError.changed),
    );

    await expectLater(
      space.addPledge(fundId: 'fund-build', name: ' ', amount: '10'),
      throwsA(ChurchInputError.pledger),
    );
    await space.addPledge(
      fundId: 'fund-build',
      name: 'Okafor family',
      amount: '50000',
    );
    expect(transport.last, {
      'action': 'add_pledge',
      'fund_id': 'fund-build',
      'member_ids': [],
      'name': 'Okafor family',
      'amount': 50000,
    });

    // Someone else records a payment: the stale payment is refused.
    final pledge = snap(container).pledges.first;
    transport.pledges.first['paid'] = 40000;
    await expectLater(
      space.payPledge(pledge, pledge.outstanding),
      throwsA(ChurchInputError.changed),
    );
    final fresh = snap(container).pledges.first;
    await space.payPledge(fresh, fresh.outstanding);
    expect(transport.last, {
      'action': 'pay_pledge',
      'id': fresh.id,
      'amount': 10000,
    });
    expect(snap(container).pledges.first.outstanding, 0);
  });

  test(
    'a member without can_manage is refused when recording a gift',
    () async {
      final (container, transport) = open(manager: false);
      final space = await ready(container);
      await expectLater(
        space.recordGift(fundId: 'fund-off', amount: '100', method: 'cash'),
        throwsA(isA<AccountFailure>()),
      );
      expect(transport.gifts, hasLength(1));
    },
  );

  for (final manager in [true, false]) {
    testWidgets(
      manager
          ? 'a manager records a gift and sees fund tools'
          : 'a member sees giving and pledges without the tools',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(390, 844);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetPhysicalSize);
        final (container, transport) = open(manager: manager);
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
        await tap(find.text('Giving').first);
        expect(find.text('Okafor family'), findsOneWidget);
        expect(
          find.text('+ Add pledge'),
          manager ? findsOneWidget : findsNothing,
        );
        expect(
          find.text('Manage funds'.toUpperCase()),
          manager ? findsOneWidget : findsNothing,
        );
        if (manager) {
          await tap(find.text('Record giving'));
          await tap(find.text('Record'));
          expect(
            find.text(
              'Enter an amount greater than zero, with up to two decimal '
              'places.',
            ),
            findsOneWidget,
          );
          final fields = find.byType(TextField);
          await tester.enterText(fields.first, '750');
          await tester.enterText(fields.last, 'Building fund');
          await tap(find.text('Record'));
          expect(transport.last?['action'], 'record_giving');
          final gift = transport.last?['giving'] as Map;
          expect(gift['amount'], 750);
          expect(gift['note'], 'Building fund');
        }
        await tester.pumpWidget(const SizedBox());
        container.dispose();
      },
    );
  }
}

class _GivingTransport implements NetworkCallsRepository {
  _GivingTransport({required this.manager});

  final bool manager;
  Map<String, dynamic>? last;
  final funds = <Map<String, dynamic>>[
    {'id': 'fund-tithe', 'name': 'Tithes', 'kind': 'tithe', 'builtin': true},
    {
      'id': 'fund-off',
      'name': 'Offerings',
      'kind': 'offering',
      'builtin': true,
    },
    {
      'id': 'fund-build',
      'name': 'Building fund',
      'kind': 'project',
      'target': 5000000,
      'builtin': false,
    },
  ];
  final gifts = <Map<String, dynamic>>[
    {
      'id': 'gift-1',
      'fund_id': 'fund-tithe',
      'amount': 15000.5,
      'method': 'transfer',
      'date': _day(-1),
      'name': 'Ada',
    },
  ];
  final pledges = <Map<String, dynamic>>[
    {
      'id': 'pledge-1',
      'fund_id': 'fund-build',
      'name': 'Okafor family',
      'amount': 100000,
      'paid': 30000,
    },
  ];

  Map<String, dynamic> get _church => {
    'name': 'Fixture chapel',
    'services': [],
    'funds': funds,
    'giving': gifts,
    'pledges': pledges,
    'units': [],
    'prayers': [],
    'first_timers': [],
    'can_manage': manager,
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
    final payload = switch (path) {
      '/church/get-church/church/' => _church,
      '/workspace/list-members/church/' => {'items': [], 'total_pages': 1},
      '/notification/get-unread-count/church/' => {'unread': 0},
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
    last = request;
    if (!manager) {
      return ApiResponse<T>.error(
        'Only church admins can do that.',
        statusCode: 403,
        failureType: NetworkFailureType.forbidden,
      );
    }
    switch (request['action']) {
      case 'record_giving':
        gifts.add({
          'id': 'gift-${gifts.length + 1}',
          ...(request['giving'] as Map<String, dynamic>),
        });
      case 'save_fund':
        if (request['id'] case final String id) {
          funds.singleWhere((f) => f['id'] == id).addAll(request);
        } else {
          funds.add({'id': 'fund-${funds.length}', ...request});
        }
      case 'delete_fund':
        funds.removeWhere((f) => f['id'] == request['id']);
      case 'add_pledge':
        pledges.insert(0, {
          'id': 'pledge-${pledges.length + 1}',
          ...request,
          'paid': 0,
        });
      case 'pay_pledge':
        final pledge = pledges.singleWhere((p) => p['id'] == request['id']);
        pledge['paid'] = (pledge['paid'] as num) + (request['amount'] as num);
    }
    return ApiResponse.success(_church as T);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
