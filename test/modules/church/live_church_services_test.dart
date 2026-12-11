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

  (ProviderContainer, _ChurchTransport) open({required bool manager}) {
    final transport = _ChurchTransport(manager: manager);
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

  test(
    'parses services, rosters and attendance in date and time order',
    () async {
      final (container, _) = open(manager: true);
      await ready(container);
      final services = container.read(provider).requireValue.snapshot.services;
      expect(services.map((s) => s.title), [
        'Last Sunday',
        'Midweek service',
        'Sunday worship',
      ]);
      final midweek = services[1];
      expect(midweek.at.hour, 18);
      expect(midweek.roster.map((s) => (s.role, s.personId, s.name)), [
        ('Worship', 'u-dayo', ''),
        ('Ushers', null, 'Grace'),
        ('Media', null, ''),
      ]);
      expect(services.first.total, 210);
      final record = midweek.toRecord({'u-dayo': 'Dayo Bello'});
      expect(
        record.fields['serve'],
        'Dayo Bello|Worship\nGrace|Ushers\n|Media',
      );
      expect(record.group, 'Hall B');
      expect(record.person, 'Pastor Ade');
    },
  );

  test('a manager saves, rosters, counts and deletes services', () async {
    final (container, transport) = open(manager: true);
    final space = await ready(container);

    await expectLater(
      space.saveService(title: ' ', date: DateTime.now(), time: ''),
      throwsA(ChurchInputError.title),
    );
    await expectLater(
      space.saveService(title: 'Vigil', date: DateTime.now(), time: '25:00'),
      throwsA(ChurchInputError.time),
    );
    await space.saveService(
      title: ' Night of praise ',
      date: DateTime.now(),
      time: '21:00',
      venue: 'Main hall',
    );
    expect(transport.last, {
      'action': 'save_service',
      'service': {
        'title': 'Night of praise',
        'date': _day(0),
        'time': '21:00',
        'venue': 'Main hall',
      },
    });

    await expectLater(
      space.setRoster('svc-mid', [
        (role: 'Reading', personId: null, name: ' '),
      ]),
      throwsA(ChurchInputError.person),
    );
    await space.setRoster('svc-mid', [
      (role: 'Worship', personId: 'u-dayo', name: ''),
      (role: ' Reading ', personId: null, name: 'Chinwe'),
    ]);
    expect(transport.last, {
      'action': 'set_roster',
      'id': 'svc-mid',
      'roster': [
        {'role': 'Worship', 'person_id': 'u-dayo'},
        {'role': 'Reading', 'name': 'Chinwe'},
      ],
    });

    await space.recordAttendance('svc-mid', {
      'men': 40,
      'women': 70,
      'children': 12,
      'online': 31,
    });
    expect(transport.last, {
      'action': 'record_attendance',
      'id': 'svc-mid',
      'attendance': {
        'men': 40,
        'women': 70,
        'children': 12,
        'online': 31,
        'first_timers': 3,
      },
    });
    await expectLater(
      space.recordAttendance('svc-mid', {'men': -1}),
      throwsA(ChurchInputError.count),
    );

    // Someone else renames the service: a stale delete is refused.
    final sunday = container
        .read(provider)
        .requireValue
        .snapshot
        .services
        .singleWhere((s) => s.id == 'svc-sun');
    (transport.services.singleWhere((s) => s['id'] == 'svc-sun'))['title'] =
        'Thanksgiving Sunday';
    await expectLater(
      space.deleteService(sunday),
      throwsA(ChurchInputError.changed),
    );
    final fresh = container
        .read(provider)
        .requireValue
        .snapshot
        .services
        .singleWhere((s) => s.id == 'svc-sun');
    await space.deleteService(fresh);
    expect(transport.services.any((s) => s['id'] == 'svc-sun'), isFalse);
  });

  test('a member without can_manage is refused by the server', () async {
    final (container, transport) = open(manager: false);
    final space = await ready(container);
    expect(container.read(provider).requireValue.snapshot.canManage, isFalse);
    await expectLater(
      space.saveService(title: 'Vigil', date: DateTime.now(), time: ''),
      throwsA(
        isA<AccountFailure>().having(
          (f) => f.type,
          'type',
          NetworkFailureType.forbidden,
        ),
      ),
    );
    expect(transport.services, hasLength(3));
  });

  for (final manager in [true, false]) {
    testWidgets(
      manager
          ? 'a manager sees service tools and records attendance'
          : 'a member sees the services without the manager tools',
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
        await tap(find.text('Services'));
        expect(find.text('Midweek service'), findsOneWidget);
        expect(find.text('Dayo Bello'), findsOneWidget);
        expect(find.text('Grace'), findsOneWidget);
        // The open role asks for someone and isn't counted as filled.
        expect(find.text('Pick someone'), findsOneWidget);
        expect(find.text('2/3'), findsOneWidget);
        expect(
          find.text('+ Add service'),
          manager ? findsOneWidget : findsNothing,
        );
        expect(
          find.byTooltip('Service options'),
          manager ? findsWidgets : findsNothing,
        );
        if (manager) {
          await tap(find.text('Record attendance'));
          await tap(find.textContaining('Save').last);
          expect(transport.last?['action'], 'record_attendance');
        }
        await tester.pumpWidget(const SizedBox());
        container.dispose();
      },
    );
  }
}

class _ChurchTransport implements NetworkCallsRepository {
  _ChurchTransport({required this.manager});

  final bool manager;
  Map<String, dynamic>? last;
  final services = <Map<String, dynamic>>[
    {
      'id': 'svc-sun',
      'title': 'Sunday worship',
      'date': _day(3),
      'time': '08:00',
    },
    {
      'id': 'svc-mid',
      'title': 'Midweek service',
      'date': _day(0),
      'time': '18:00',
      'venue': 'Hall B',
      'minister': 'Pastor Ade',
      'roster': [
        {'role': 'Worship', 'person_id': 'u-dayo'},
        {'role': 'Ushers', 'name': 'Grace'},
        // A default role nobody fills yet, as the web starts them.
        {'role': 'Media', 'person_id': null, 'name': null},
      ],
      'attendance': {
        'men': 38,
        'women': 70,
        'children': 0,
        'online': 31,
        'first_timers': 3,
      },
    },
    {
      'id': 'svc-last',
      'title': 'Last Sunday',
      'date': _day(-4),
      'attendance': {
        'men': 60,
        'women': 100,
        'children': 30,
        'online': 20,
        'first_timers': 4,
      },
    },
  ];

  Map<String, dynamic> get _church => {
    'name': 'Fixture chapel',
    'services': services,
    'funds': [],
    'giving': [],
    'pledges': [],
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
      '/workspace/list-members/church/' => {
        'items': [
          {
            'user': {
              'id': 'u-dayo',
              'first_name': 'Dayo',
              'last_name': 'Bello',
            },
          },
        ],
        'total_pages': 1,
      },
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
    expectSync(path, '/church/action/church/');
    final request = Map<String, dynamic>.from(data as Map);
    last = request;
    if (!manager) {
      return ApiResponse<T>.error(
        'Only church admins can do that.',
        statusCode: 403,
        failureType: NetworkFailureType.forbidden,
      );
    }
    Map<String, dynamic> row(String id) =>
        services.singleWhere((s) => s['id'] == id);
    switch (request['action']) {
      case 'save_service':
        final service = Map<String, dynamic>.from(request['service'] as Map);
        if (service['id'] case final String id) {
          row(id).addAll(service);
        } else {
          services.add({'id': 'svc-${services.length}', ...service});
        }
      case 'delete_service':
        services.removeWhere((s) => s['id'] == request['id']);
      case 'set_roster':
        row(request['id'] as String)['roster'] = request['roster'];
      case 'record_attendance':
        row(request['id'] as String)['attendance'] = request['attendance'];
    }
    return ApiResponse.success(_church as T);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
