import 'dart:ui';
import 'dart:async';

import 'package:auto_route/auto_route.dart';
import 'package:dio/dio.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sabi_pipu_tms/app/tms_app.dart';
import 'package:sabi_pipu_tms/core/config/environment.dart';
import 'package:sabi_pipu_tms/core/network/api_response.dart';
import 'package:sabi_pipu_tms/core/network/network_calls_repository.dart';
import 'package:sabi_pipu_tms/modules/authentication/application/account_session.dart';
import 'package:sabi_pipu_tms/modules/authentication/domain/account.dart';
import 'package:sabi_pipu_tms/modules/family/presentation/household_screen.dart';
import 'package:sabi_pipu_tms/modules/home/application/live_home.dart';
import 'package:sabi_pipu_tms/modules/home/data/live_dashboard_data.dart';
import 'package:sabi_pipu_tms/modules/home/data/live_space_projection.dart';
import 'package:sabi_pipu_tms/router/router_config.dart';
import 'package:sabi_pipu_tms/router/tms_routes.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/english_catalog.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late EnglishCatalog catalog;

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await EasyLocalization.ensureInitialized();
    catalog = await EnglishCatalog.preload();
  });

  testWidgets(
    'live routing rejects a cross-workspace section and opens Household from Family More',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 844);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final business = _workspace('business');
      final family = _workspace('family');
      var businessLoads = 0;
      final transport = _RoutesTransport();
      final container = ProviderContainer.test(
        overrides: [
          environmentProvider.overrideWithValue(
            const AppEnvironment(source: DataSource.live),
          ),
          networkCallsRepositoryProvider.overrideWithValue(transport),
          accountWorkspacesProvider.overrideWith(
            (_) async => [business, family],
          ),
          liveHomeProvider(business).overrideWith((_) async {
            businessLoads++;
            return (data: LiveHomeData(business, {}, {}), space: null);
          }),
          liveHomeProvider(family).overrideWith((_) async {
            final data = LiveHomeData(family, {
              'context': {'role': 'owner'},
            }, {});
            return (data: data, space: projectLiveWorkspace(data));
          }),
        ],
      );
      container
          .read(accountSessionProvider.notifier)
          .update(
            const Account(
              id: 'parent',
              email: 'fixture@example.test',
              firstName: 'Jo',
              lastName: 'Lee',
              verified: true,
            ),
          );
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: TmsApp(assetLoader: catalog),
        ),
      );
      await tester.pump();
      final router = container.read(routerConfigProvider);
      await router.replaceAll([NamedRoute(TmsRoute.home.name)]);
      await tester.pumpAndSettle();
      expect(businessLoads, 1);

      unawaited(router.pushPath('/workspace/plan?section=school'));
      await tester.pumpAndSettle();
      expect(
        find.text('This section isn’t connected to your workspace yet.'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
      await router.maybePop();
      await tester.pumpAndSettle();
      expect(businessLoads, 2);

      container.read(liveWorkspaceSelectionProvider.notifier).select(family);
      await router.replaceAll([NamedRoute(TmsRoute.more.name)]);
      await tester.pumpAndSettle();
      expect(find.text('Projects'), findsNothing);
      final household = find.text('Household');
      await tester.ensureVisible(household);
      await tester.pumpAndSettle();
      await tester.tap(household);
      await tester.pumpAndSettle();
      expect(router.current.path, TmsRoute.household.path);
      expect(find.byType(HouseholdScreen), findsOneWidget);
      expect(transport.paths, contains('/workspace/list-members/family/'));

      unawaited(router.pushPath('/workspace/plan?section=invoices'));
      await tester.pumpAndSettle();
      expect(
        find.text('This section isn’t connected to your workspace yet.'),
        findsOneWidget,
      );
      expect(
        transport.paths.where((path) => path.contains('invoice')),
        isEmpty,
      );
    },
  );
}

AccountWorkspace _workspace(String kind) => AccountWorkspace.fromJson({
  'id': kind,
  'kind': kind,
  'name': kind,
  'approval_status': 'approved',
});

class _RoutesTransport implements NetworkCallsRepository {
  final paths = <String>[];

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
    paths.add(path);
    final body = switch (path) {
      '/people/list-statuses/family/' ||
      '/school/list-items/family/' => <dynamic>[],
      '/notification/get-unread-count/business/' ||
      '/notification/get-unread-count/family/' => {'unread': 0},
      '/home/get-family/family/' => {'points': [], 'rewards': []},
      '/home/get-space/family/' => {'modules': []},
      '/workspace/list-members/family/' => {'items': []},
      '/people/my-context/family/' => {'role': 'owner'},
      _ => <String, dynamic>{},
    };
    return ApiResponse.success(body as T);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
