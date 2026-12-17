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

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late EnglishCatalog catalog;

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await EasyLocalization.ensureInitialized();
    catalog = await EnglishCatalog.preload();
  });

  Future<(ProviderContainer, _HomeTransport)> start(
    WidgetTester tester, {
    required bool manager,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 1600);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final transport = _HomeTransport(manager: manager);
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
    await _tap(tester, splash);
    return (container, transport);
  }

  testWidgets('Programmes start from a church template, as on the web', (
    tester,
  ) async {
    final (container, transport) = await start(tester, manager: true);
    await _tap(tester, find.text('More'));
    await _tap(tester, find.text('Programmes'));
    expect(find.text('Start a programme'), findsOneWidget);
    expect(find.text('No programmes yet'), findsOneWidget);
    expect(find.text('Welfare drive'), findsOneWidget);

    await _tap(tester, find.text('Harvest thanksgiving'));
    expect(find.text('New programme'), findsOneWidget);
    expect(find.text('Workers on this programme'), findsOneWidget);
    expect(find.text('9 tasks · 4 stages'), findsOneWidget);
    expect(find.text('Thanksgiving day'), findsOneWidget);

    await _tap(tester, find.text('Create programme'));
    final created = transport.projectWrites.first;
    expect(created['name'], 'Harvest thanksgiving');
    expect(created['approval_policy'], 'pm');
    // The plan is kept as a draft first, then published.
    expect(
      [
        for (final w in transport.projectWrites.skip(1))
          (w['plan'] as Map)['draft'],
      ],
      [true, false],
    );
    expect(
      (transport.projectWrites.last['plan'] as Map)['tasks'],
      hasLength(9),
    );
    expect(find.text('New programme'), findsNothing);
    await tester.pumpWidget(const SizedBox());
    container.dispose();
  });

  for (final manager in [true, false]) {
    testWidgets(
      manager
          ? 'Church Home has the tabs, every quick add and the web More'
          : 'a member quick adds only what members may',
      (tester) async {
        final (container, transport) = await start(tester, manager: manager);
        Future<void> tap(Finder finder) => _tap(tester, finder);
        expect(find.text('Assignments'), findsOneWidget);
        expect(find.text('More'), findsOneWidget);
        expect(
          find.text('3 of 6 workers sent today’s summary'),
          findsOneWidget,
        );

        await tap(find.byTooltip('Quick add'));
        for (final label in ['New assignment', 'Post notice']) {
          expect(find.text(label), findsOneWidget, reason: label);
        }
        expect(find.text('Prayer request'), findsWidgets);
        for (final label in [
          'Add first-timer',
          'Record giving',
          'Record attendance',
        ]) {
          expect(
            find.text(label),
            manager ? findsOneWidget : findsNothing,
            reason: label,
          );
        }

        await tap(find.text('Post notice'));
        expect(find.text('Post a notice'), findsOneWidget);
        await tester.enterText(find.byType(TextField), '  Choir at 4pm  ');
        await tap(find.text('Post'));
        expect(transport.spaceWrites.single, {
          'module': 'notices',
          'action': 'add',
          'fields': {'title': 'Choir at 4pm'},
        });

        await tap(find.text('More'));
        // The web sidebar's names, in the church's words.
        for (final label in [
          'Services',
          'Giving',
          'Units',
          'Prayer requests',
          'First-timers',
          'Notices',
          'Programmes',
          'Service check-in',
          'Members & units',
          'Birthdays',
          'Visitors',
        ]) {
          await tester.scrollUntilVisible(
            find.text(label).last,
            200,
            scrollable: find.byType(Scrollable).last,
          );
          expect(find.text(label), findsWidgets, reason: label);
        }
        await tester.pumpWidget(const SizedBox());
        container.dispose();
      },
    );
  }
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

class _HomeTransport implements NetworkCallsRepository {
  _HomeTransport({required this.manager});

  final bool manager;
  final spaceWrites = <Map<String, dynamic>>[];
  final projectWrites = <Map<String, dynamic>>[];
  final notices = <Map<String, dynamic>>[];

  Map<String, dynamic> get _space => {
    'modules': [
      {'key': 'notices', 'items': notices},
    ],
  };

  Map<String, dynamic> get _church => {
    'name': 'Fixture chapel',
    'services': [],
    'funds': [
      {'id': 'f-tithe', 'name': 'Tithes', 'kind': 'tithe', 'builtin': true},
    ],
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
      '/home/get-space/church/' => _space,
      '/project/list-projects/church/' => {'items': <Object>[]},
      '/project/list-plans/church/' => <Object>[],
      '/notification/get-unread-count/church/' => {'unread': 0},
      '/routine/list-summaries/church/' => {
        'items': [
          for (var i = 0; i < 6; i++) {'user_id': 'u-$i', 'submitted': i < 3},
        ],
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
    final body = Map<String, dynamic>.from(data as Map);
    if (path == '/project/create-project/church/') {
      projectWrites.add(body);
      return ApiResponse.success(
        {
              'id': 'prog-1',
              'name': body['name'],
              'health': 'on_track',
              'owner': {'id': 'u-me', 'first_name': 'Fixture'},
            }
            as T,
      );
    }
    expectSync(path, '/home/space-action/church/');
    spaceWrites.add(body);
    notices.add({
      'id': 'n-${notices.length + 1}',
      'text': (body['fields'] as Map)['title'],
      'at': DateTime.utc(2026, 12, 11, 9).toIso8601String(),
    });
    return ApiResponse.success(_space as T);
  }

  @override
  Future<ApiResponse<T>> put<T>(
    String path, {
    Object? data,
    Map<String, dynamic>? queryParameters,
    bool withToken = true,
    CancelToken? cancelToken,
    bool logResponse = false,
    ProgressCallback? onSendProgress,
    ProgressCallback? onReceiveProgress,
  }) async {
    expectSync(path, '/project/update-plan/prog-1/');
    projectWrites.add(Map<String, dynamic>.from(data as Map));
    return ApiResponse.success(<String, dynamic>{} as T);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
