import 'package:dio/dio.dart';
import 'package:auto_route/auto_route.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sabi_pipu_tms/modules/event/presentation/live_event_screen.dart';
import 'package:sabi_pipu_tms/app/tms_app.dart';
import 'package:sabi_pipu_tms/core/config/environment.dart';
import 'package:sabi_pipu_tms/core/network/api_response.dart';
import 'package:sabi_pipu_tms/core/network/network_calls_repository.dart';
import 'package:sabi_pipu_tms/core/network/token_utils.dart';
import 'package:sabi_pipu_tms/modules/authentication/presentation/account_screen.dart';
import 'package:sabi_pipu_tms/modules/home/application/live_home.dart';
import 'package:sabi_pipu_tms/modules/home/presentation/home_screen.dart';
import 'package:sabi_pipu_tms/modules/profile/presentation/profile_screen.dart';
import 'package:sabi_pipu_tms/router/router_config.dart';
import 'package:sabi_pipu_tms/router/tms_routes.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('live sign-in opens approved Home and can switch workspaces', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    late Map<String, dynamic> catalog;
    await tester.runAsync(() async {
      await EasyLocalization.ensureInitialized();
      catalog = (await const RootBundleAssetLoader().load(
        'assets/translations',
        const Locale('en'),
      ))!;
    });

    final calls = _AccountCalls();
    final container = ProviderContainer.test(
      overrides: [
        environmentProvider.overrideWithValue(
          const AppEnvironment(source: DataSource.live),
        ),
        networkCallsRepositoryProvider.overrideWithValue(calls),
      ],
    );

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: TmsApp(assetLoader: _Catalog(catalog)),
      ),
    );
    await tester.pump();
    final router = container.read(routerConfigProvider);
    await router.replaceAll([NamedRoute(TmsRoute.signIn.name)]);
    await tester.pumpAndSettle();

    expect(find.text('Try a demo'), findsNothing);
    expect(find.byType(TextField), findsNWidgets(2));
    await tester.enterText(find.byType(TextField).first, 'member@example.test');
    await tester.enterText(find.byType(TextField).last, 'fixture-password');
    final signIn = find.widgetWithText(FilledButton, 'Sign in');
    await tester.ensureVisible(signIn);
    await tester.tap(signIn);
    // The loading page ticks off each step, then opens Home by itself.
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('Getting your day ready…'), findsOneWidget);
    expect(calls.loginPayload, {
      'email': 'member@example.test',
      'password': 'fixture-password',
      'remember_me': true,
    });
    expect(await TokenUtils().getAccessToken(), 'fixture-access-token');
    await _waitForDashboard(tester, 'Fixture task');
    expect(find.byType(LiveHomeScreen), findsOneWidget);
    expect(find.text('Fixture Company'), findsOneWidget);
    await tester.tap(find.byTooltip('Quick create'));
    await tester.pumpAndSettle();
    expect(find.text('Ari?'), findsOneWidget);
    await tester.tap(find.byTooltip('Close quick create'));
    await tester.pumpAndSettle();
    final company = container.read(activeLiveWorkspaceProvider)!;
    final companyState = container.read(liveHomeProvider(company));
    expect(companyState.hasValue, isTrue, reason: companyState.toString());
    expect(find.text('1 due today'), findsOneWidget);
    expect(find.text('Fixture task'), findsOneWidget);

    expect(find.text('Fixture Daily Status Update'), findsOneWidget);
    expect(find.text('Weekdays'), findsOneWidget);
    expect(find.textContaining('Due by'), findsOneWidget);
    final today = find.text('Today');
    final yesterday = find.text('Fri');
    expect(
      tester.getCenter(today).dx,
      greaterThan(tester.getCenter(yesterday).dx),
    );
    final logReport = find.text("Log today's report");
    await tester.ensureVisible(logReport);
    await tester.tap(logReport);
    await tester.pumpAndSettle();
    expect(find.text('Fixture report question'), findsOneWidget);
    await router.maybePop();
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Search tasks, people or actions'));
    await tester.tap(find.text('Search tasks, people or actions'));
    await tester.pumpAndSettle();
    expect(router.current.path, TmsRoute.search.path);
    expect(find.byType(TextField), findsOneWidget);
    await router.maybePop();
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('My profile'));
    await tester.pumpAndSettle();
    expect(router.current.path, TmsRoute.profile.path);
    expect(find.byType(ProfileScreen), findsOneWidget);
    expect(find.text('Ari Lee'), findsOneWidget);
    expect(find.byTooltip('Edit profile'), findsOneWidget);
    expect(find.text('0 direct reports'), findsOneWidget);
    expect(find.text('Streak history'), findsOneWidget);
    expect(find.text('Last 90 days'), findsOneWidget);
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(router.topRoute.name, TmsRoute.home.name);

    await tester.tap(find.text('More'));
    await tester.pumpAndSettle();
    // More has no Account & workspaces tile; the web design has none.
    expect(find.text('Account & workspaces'), findsNothing);
    router.push(NamedRoute(TmsRoute.account.name)).ignore();
    await tester.pumpAndSettle();
    expect(find.byType(AccountScreen), findsOneWidget);
    expect(find.text('Fixture Event'), findsOneWidget);
    await tester.ensureVisible(find.text('Fixture Event'));
    await tester.tap(find.text('Fixture Event'));
    await tester.pumpAndSettle();
    await _waitForDashboard(tester, 'Fixture Event');
    final guests = find.text('Guest list').first;
    await tester.ensureVisible(guests);
    await tester.tap(guests);
    await tester.pumpAndSettle();
    // Guests are live, so Home opens the Event planner's guest list, where
    // each name is rich text ("name ×party").
    final guest = find.textContaining('Fixture guest', findRichText: true);
    for (var i = 0; i < 30 && guest.evaluate().isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.byType(LiveEventScreen), findsOneWidget);
    expect(find.text('Check-in at the door'), findsOneWidget);
    expect(guest, findsOneWidget);

    // The event screen has Home's header and bar, so Account opens by route.
    expect(find.byTooltip('Your account'), findsNothing);
    router.push(NamedRoute(TmsRoute.account.name)).ignore();
    await tester.pumpAndSettle();
    final addWorkspace = find.text('Add a workspace');
    await tester.ensureVisible(addWorkspace);
    await tester.tap(addWorkspace);
    await tester.pumpAndSettle();
    expect(find.text('Specials'), findsOneWidget);
    await router.replaceAll([NamedRoute(TmsRoute.account.name)]);
    await tester.pumpAndSettle();

    final signOut = find.widgetWithText(TextButton, 'Sign out');
    await tester.ensureVisible(signOut);
    await tester.pumpAndSettle();
    // Sign out asks first; Cancel keeps the session.
    await tester.tap(signOut);
    await tester.pumpAndSettle();
    expect(find.text('Sign out?'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(router.current.path, TmsRoute.account.path);
    expect(await TokenUtils().getAccessToken(), 'fixture-access-token');

    await tester.tap(signOut);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Sign out'));
    // Welcome's artwork keeps animating, so pump frames instead of settling.
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
      // Straight to Welcome: no signed-out Account page in between.
      expect(find.widgetWithText(FilledButton, 'Sign in'), findsNothing);
    }
    expect(router.current.path, TmsRoute.welcome.path);
    expect(await TokenUtils().getAccessToken(), isNull);
  });
}

Future<void> _waitForDashboard(WidgetTester tester, String title) async {
  for (
    var attempt = 0;
    attempt < 60 && find.text(title).evaluate().isEmpty;
    attempt++
  ) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

class _Catalog extends AssetLoader {
  const _Catalog(this.catalog);

  final Map<String, dynamic> catalog;

  @override
  Future<Map<String, dynamic>> load(String path, Locale locale) async =>
      catalog;
}

class _AccountCalls implements NetworkCallsRepository {
  Object? loginPayload;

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
    final dashboard = switch (path) {
      '/workspace/list-workspaces/' => {
        'items': [
          {
            'id': 'pending',
            'kind': 'family',
            'name': 'Fixture Pending',
            'approval_status': 'pending',
          },
          {
            'id': 'one',
            'kind': 'business',
            'name': 'Fixture Company',
            'approval_status': 'approved',
          },
          {
            'id': 'two',
            'kind': 'specials',
            'subtype': 'event',
            'name': 'Fixture Event',
            'approval_status': 'approved',
          },
        ],
        'total_pages': 1,
      },
      '/task/get-summary/one/' => {
        'my_tasks': {'due_today': 1, 'overdue': 0},
        'review': {'waiting': 0},
      },
      '/task/list-tasks/one/' => {
        'items': [
          {'title': 'Fixture task'},
        ],
      },
      '/routine/list-my-routines/one/' => {
        'items': [
          {
            'routine': {
              'id': 'fixture-routine',
              'kind': 'report',
              'title': 'Fixture Daily Status Update',
              'frequency': 'weekdays',
              'due_time': '17:00',
            },
            'current_occurrence': {'date': '2026-11-28', 'state': 'open'},
            'occurrences': [
              {'date': '2026-11-27', 'state': 'done'},
              {'date': '2026-11-25', 'state': 'missed'},
            ],
          },
        ],
      },
      '/routine/get-routine/fixture-routine/' => {
        'fields': [
          {
            'id': 'fixture-question',
            'label': 'Fixture report question',
            'field_type': 'short',
          },
        ],
      },
      '/people/get-person/one/live-widget-fixture/' => {
        'first_name': 'Ari',
        'last_name': 'Lee',
        'job_title': 'Engineer',
      },
      '/gamification/get-profile/one/live-widget-fixture/' => {
        'points': 640,
        'streak': 4,
        'level': 2,
      },
      '/report/get-person/one/live-widget-fixture/' => {'streak_heatmap': []},
      '/people/list-statuses/one/' => <dynamic>[],
      '/event/get-event/two/' => {'name': 'Fixture Event'},
      '/event/list-guests/two/' => {
        'items': [
          {'id': 'fixture-guest', 'name': 'Fixture guest', 'rsvp': 'attending'},
        ],
      },
      _ => <String, dynamic>{},
    };
    expect(withToken, isTrue);
    return ApiResponse<T>.success(dashboard as T, statusCode: 200);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) {
    final path = invocation.positionalArguments.first;
    if (path == '/auth/login/') {
      expect(invocation.namedArguments[#withToken], isFalse);
      loginPayload = invocation.namedArguments[#data];
      return Future.value(
        ApiResponse<Map<String, dynamic>>.success({
          'user': {
            'id': 'live-widget-fixture',
            'email': 'member@example.test',
            'first_name': 'Ari',
            'last_name': 'Lee',
            'is_verified': true,
          },
          'access_token': 'fixture-access-token',
          'token_type': 'bearer',
        }, statusCode: 200),
      );
    }
    return super.noSuchMethod(invocation);
  }
}
