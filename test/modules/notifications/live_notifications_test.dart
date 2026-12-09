import 'package:auto_route/auto_route.dart';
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
import 'package:sabi_pipu_tms/modules/authentication/domain/account.dart';
import 'package:sabi_pipu_tms/modules/authentication/data/auth_repository.dart';
import 'package:sabi_pipu_tms/modules/home/application/live_home.dart';
import 'package:sabi_pipu_tms/modules/home/data/live_dashboard_data.dart';
import 'package:sabi_pipu_tms/modules/notifications/domain/notification_filter.dart';
import 'package:sabi_pipu_tms/shared/design/tms_icons.dart';
import 'package:sabi_pipu_tms/modules/notifications/presentation/widgets/live_notification_bell.dart';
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

  testWidgets('Home opens the scoped inbox and read actions update the badge', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final transport = _NotificationTransport();
    final workspace = AccountWorkspace.fromJson({
      'id': 'fixture-workspace',
      'name': 'Fixture Company',
      'kind': 'business',
      'approval_status': 'approved',
    });
    final container = ProviderContainer.test(
      overrides: [
        environmentProvider.overrideWithValue(
          const AppEnvironment(source: DataSource.live),
        ),
        networkCallsRepositoryProvider.overrideWithValue(transport),
        authRepositoryProvider.overrideWithValue(const _FixtureAuth()),
        accountWorkspacesProvider.overrideWith((ref) async => [workspace]),
        liveHomeProvider(workspace).overrideWith(
          (ref) async => (data: LiveHomeData(workspace, {}, {}), space: null),
        ),
      ],
    );
    container.read(accountSessionProvider.notifier).update(_fixtureAccount);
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

    final bell = find.byType(LiveNotificationBell);
    Finder badge(String value) =>
        find.descendant(of: bell, matching: find.text(value));
    for (
      var attempt = 0;
      attempt < 30 && badge('2').evaluate().isEmpty;
      attempt++
    ) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(badge('2'), findsOneWidget, reason: router.currentPath);
    await tester.tap(find.byTooltip('Notifications'));
    await tester.pumpAndSettle();
    expect(router.current.path, '/notifications');
    expect(tester.getSize(find.text('Notifications')).height, lessThan(35));
    expect(
      tester.getSize(find.widgetWithText(TextButton, 'Mark all read')).width,
      lessThanOrEqualTo(128),
    );

    Finder tabCount(NotificationFilter filter, String count) => find.descendant(
      of: find.byKey(ValueKey(filter)),
      matching: find.text(count),
    );
    expect(tabCount(NotificationFilter.all, '3'), findsOneWidget);
    expect(tabCount(NotificationFilter.mentions, '1'), findsOneWidget);
    expect(tabCount(NotificationFilter.reviews, '1'), findsOneWidget);
    expect(tabCount(NotificationFilter.unread, '2'), findsOneWidget);
    expect(find.text('Unread only'), findsNothing);
    expect(
      tester
          .getCenter(find.byKey(const ValueKey(NotificationFilter.unread)))
          .dy,
      tester.getCenter(find.byKey(const ValueKey(NotificationFilter.all))).dy,
    );
    expect(find.byIcon(TmsIcons.checkSquare), findsOneWidget);
    expect(find.byIcon(TmsIcons.check), findsOneWidget);
    expect(find.text('Fixture task assigned'), findsOneWidget);
    expect(find.text('Fixture already read'), findsOneWidget);
    await tester.tap(find.text('Load more'));
    await tester.pumpAndSettle();
    expect(find.text('Fixture mention'), findsOneWidget);
    expect(transport.pages, [(false, null, 1), (false, null, 2)]);
    await tester.tap(find.text('Mentions'));
    await tester.pumpAndSettle();
    expect(transport.pages.last, (false, 'mentions', 1));
    expect(find.text('Fixture mention'), findsOneWidget);
    expect(find.byIcon(TmsIcons.mention), findsOneWidget);
    expect(find.text('Fixture already read'), findsNothing);
    await tester.tap(find.text('Reviews'));
    await tester.pumpAndSettle();
    expect(transport.pages.last, (false, 'reviews', 1));
    expect(find.text('Fixture already read'), findsOneWidget);
    expect(find.text('Fixture mention'), findsNothing);
    await tester.tap(find.text('All'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Fixture task assigned'));
    await tester.pumpAndSettle();
    expect(transport.writes, ['/notification/mark-read/task/']);
    expect(router.current.path, TmsRoute.task.path);
    expect(find.text('Fixture task detail'), findsOneWidget);
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(router.current.path, TmsRoute.notifications.path);
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(badge('1'), findsOneWidget);

    await tester.tap(find.byTooltip('Notifications'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Unread'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Unread'));
    await tester.pumpAndSettle();
    expect(transport.pages.last, (true, null, 1));
    expect(tabCount(NotificationFilter.unread, '1'), findsOneWidget);
    expect(find.text('Fixture task assigned'), findsNothing);
    expect(find.text('Fixture already read'), findsNothing);
    expect(find.text('Fixture mention'), findsOneWidget);

    await tester.tap(find.text('Mark all read'));
    await tester.pumpAndSettle();
    expect(
      transport.writes.last,
      '/notification/mark-all-read/fixture-workspace/',
    );
    expect(find.text('Fixture mention'), findsNothing);
    expect(tabCount(NotificationFilter.unread, '0'), findsOneWidget);
    await tester.ensureVisible(find.text('Mentions'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mentions'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Fixture mention'));
    await tester.pumpAndSettle();
    expect(router.current.path, TmsRoute.conversation.path);
    expect(find.text('Fixture external thread'), findsOneWidget);
    expect(transport.writes, hasLength(2));
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(
      find.descendant(of: bell, matching: find.byType(Badge)),
      findsNothing,
    );
  });
}

const _fixtureAccount = Account(
  id: 'fixture-account',
  email: 'member@example.test',
  firstName: 'Ari',
  lastName: 'Lee',
  verified: true,
);

class _FixtureAuth extends MockAuthRepository {
  const _FixtureAuth();

  @override
  Future<Account?> restore() async => _fixtureAccount;
}

class _NotificationTransport implements NetworkCallsRepository {
  final unread = {'task', 'mention'};
  final pages = <(bool, String?, int)>[];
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
    if (!withToken) throw StateError('Notifications require authentication');
    switch (path) {
      case '/task/get-task/fixture-task/':
        return ApiResponse<T>.success(
          <String, dynamic>{
                'id': 'fixture-task',
                'reference': 'TK-1',
                'title': 'Fixture task detail',
                'status': 'not_started',
                'priority': 'medium',
                'type': 'standalone',
              }
              as T,
        );
      case '/chat/get-conversation/fixture-thread/':
        return ApiResponse<T>.success(
          <String, dynamic>{
                'id': 'fixture-thread',
                'workspace_id': 'external-workspace',
                'kind': 'group',
                'title': 'Fixture external thread',
              }
              as T,
        );
      case '/chat/list-messages/fixture-thread/':
        return ApiResponse<T>.success(<String, dynamic>{'items': []} as T);
    }
    if (path == '/notification/get-unread-count/fixture-workspace/') {
      return ApiResponse<T>.success(
        <String, dynamic>{'unread': unread.length} as T,
      );
    }
    if (path != '/notification/list-notifications/fixture-workspace/') {
      throw StateError('Unexpected notification request');
    }
    final params = queryParameters!;
    final unreadOnly = params['unread_only'] as bool;
    final page = params['page'] as int;
    final category = params['category'] as String?;
    final pageSize = params['page_size'] as int;
    if (pageSize == 20) {
      pages.add((unreadOnly, category, page));
    } else if (pageSize != 1) {
      throw StateError('Unexpected notification page size');
    }
    final items =
        <Map<String, dynamic>>[
          _item('task', 'Fixture task assigned', 'task_assigned'),
          _item('read', 'Fixture already read', 'task_submitted'),
          _item('mention', 'Fixture mention', 'chat_mention'),
        ].where((item) {
          if (unreadOnly && item['is_read'] == true) return false;
          return switch (category) {
            'mentions' => item['kind'] == 'chat_mention',
            'reviews' => item['kind'] == 'task_submitted',
            _ => true,
          };
        }).toList();
    return ApiResponse<T>.success(
      <String, dynamic>{
            'items': items
                .skip((page - 1) * 2)
                .take(pageSize == 1 ? 1 : 2)
                .toList(),
            'total': items.length,
            'total_pages': (items.length / 2).ceil(),
          }
          as T,
    );
  }

  Map<String, dynamic> _item(String id, String message, String kind) => {
    'id': id,
    'kind': kind,
    if (id == 'task') 'task_id': 'fixture-task',
    if (id == 'mention') 'conversation_id': 'fixture-thread',
    if (id == 'mention') 'conversation_workspace_id': 'external-workspace',
    'message': message,
    'actor': {'id': id, 'first_name': 'Ari', 'last_name': 'Lee'},
    'is_read': !unread.contains(id),
    'created_at': '2026-11-19T10:00:00Z',
  };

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
  }) async {
    if (!withToken) throw StateError('Notifications require authentication');
    writes.add(path);
    switch (path) {
      case '/notification/mark-read/task/':
        unread.remove('task');
      case '/notification/mark-all-read/fixture-workspace/':
        unread.clear();
      default:
        throw StateError('Unexpected notification mutation');
    }
    return ApiResponse<T>.success(
      <String, dynamic>{'message': 'Fixture complete'} as T,
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
