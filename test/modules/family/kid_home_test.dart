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
import 'package:sabi_pipu_tms/modules/family/application/kid_home_actions.dart';
import 'package:sabi_pipu_tms/modules/family/presentation/live_kid_home.dart';
import 'package:sabi_pipu_tms/modules/family/presentation/widgets/kid_home_widgets.dart';
import 'package:sabi_pipu_tms/modules/home/presentation/live_space_dashboard.dart';
import 'package:sabi_pipu_tms/router/router_config.dart';
import 'package:sabi_pipu_tms/router/tms_routes.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/english_catalog.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late EnglishCatalog catalog;
  final workspace = AccountWorkspace.fromJson({
    'id': 'family',
    'name': 'Fixture family',
    'kind': 'family',
    'approval_status': 'approved',
  });

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await EasyLocalization.ensureInitialized();
    catalog = await EnglishCatalog.preload();
  });

  Future<ProviderContainer> open(
    WidgetTester tester,
    _FamilyNetwork network, {
    String userId = 'child',
  }) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    tester.binding.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(
      tester.binding.platformDispatcher.clearAccessibilityFeaturesTestValue,
    );
    final container = ProviderContainer.test(
      overrides: [
        environmentProvider.overrideWithValue(
          const AppEnvironment(source: DataSource.live),
        ),
        networkCallsRepositoryProvider.overrideWithValue(network),
        accountWorkspacesProvider.overrideWith((ref) async => [workspace]),
      ],
    );
    container
        .read(accountSessionProvider.notifier)
        .update(
          Account(
            id: userId,
            email: 'fixture@example.test',
            firstName: 'Ada',
            lastName: 'Tester',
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
    return container;
  }

  testWidgets(
    'Family member sees only their assignments and can complete them',
    (tester) async {
      final network = _FamilyNetwork();
      final container = await open(tester, network);
      expect(find.byType(LiveKidHome), findsOneWidget);
      expect(find.text('Hi Ada!'), findsOneWidget);
      expect(tester.widget<KidHero>(find.byType(KidHero)).points, 35);
      expect(find.text('Wash plates'), findsOneWidget);
      expect(find.text('Draw a map'), findsOneWidget);
      expect(find.text('Sent back'), findsOneWidget);
      expect(find.text('Label the rivers.'), findsOneWidget);
      expect(find.text('Next: Ice cream outing'), findsOneWidget);
      expect(find.text('Sibling chore'), findsNothing);
      expect(find.text('Name-only chore'), findsNothing);
      expect(find.text('Sibling assignment'), findsNothing);
      expect(find.text('Whole-family reminder'), findsNothing);
      expect(find.text('Parent view'), findsNothing);
      expect(find.text('Done + photo'), findsNothing);
      expect(find.text('I’ve arrived at school'), findsNothing);
      expect(find.byTooltip('Switch child'), findsNothing);

      final actions = container.read(
        kidHomeActionsProvider((
          workspace: workspace,
          userId: 'child',
        )).notifier,
      );
      await expectLater(
        actions.toggleChore('sibling-chore'),
        throwsA(isA<AccountFailure>()),
      );
      await tester.pumpAndSettle();
      expect(network.writes, isEmpty);

      await tester.tap(find.text('Wash plates'));
      await tester.pumpAndSettle();
      expect(network.writes.single.$1, '/home/space-action/family/');
      expect(network.writes.single.$2, {
        'action': 'status',
        'module': 'chores',
        'item': 'chore',
        'status': 'done',
      });
      expect(find.text('0 left'), findsOneWidget);
      expect(tester.widget<KidHero>(find.byType(KidHero)).points, 35);
      final finish = find.widgetWithText(FilledButton, 'Mark done');
      await tester.ensureVisible(finish);
      await tester.tap(finish);
      await tester.pumpAndSettle();
      expect(network.writes.last.$1, '/school/item-action/family/');
      expect(network.writes.last.$2, {
        'id': 'school',
        'action': 'done',
        'note': null,
      });
      expect(find.text('Waiting for a parent to check'), findsOneWidget);
      expect(network.writes, hasLength(2));

      final router = container.read(routerConfigProvider);
      await router.replaceAll([NamedRoute(TmsRoute.kidHome.name)]);
      await tester.pumpAndSettle();
      expect(router.current.path, TmsRoute.kidHome.path);
      expect(find.byType(LiveKidHome), findsOneWidget);
    },
  );

  testWidgets('parent keeps Family dashboard and cannot switch to Kid Home', (
    tester,
  ) async {
    final container = await open(
      tester,
      _FamilyNetwork(role: 'admin'),
      userId: 'parent',
    );
    expect(find.byType(LiveSpaceDashboard), findsOneWidget);
    final router = container.read(routerConfigProvider);
    await router.replaceAll([NamedRoute(TmsRoute.kidHome.name)]);
    await tester.pumpAndSettle();
    expect(find.byType(LiveKidHome), findsNothing);
    expect(
      find.text(
        'Sign in with a child’s Family workspace account to use Kid Home.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('a failed role check hides the dashboard and supports retry', (
    tester,
  ) async {
    final network = _FamilyNetwork(contextUnavailable: true);
    await open(tester, network);
    expect(find.byType(LiveSpaceDashboard), findsNothing);
    expect(find.byType(LiveKidHome), findsNothing);
    expect(
      find.text('Couldn’t check your Family workspace role.'),
      findsOneWidget,
    );
    network.contextUnavailable = false;
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(find.byType(LiveKidHome), findsOneWidget);
  });

  testWidgets('an unavailable points response leaves assignments usable', (
    tester,
  ) async {
    final network = _FamilyNetwork()..pointsUnavailable = true;
    await open(tester, network);
    expect(find.byType(LiveKidHome), findsOneWidget);
    expect(
      find.text('Your points are temporarily unavailable.'),
      findsOneWidget,
    );
    expect(find.byType(KidHero), findsNothing);
    expect(find.text('Wash plates'), findsOneWidget);
    expect(find.text('Draw a map'), findsOneWidget);
    network.pointsUnavailable = false;
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(tester.widget<KidHero>(find.byType(KidHero)).points, 35);
  });
}

class _FamilyNetwork implements NetworkCallsRepository {
  _FamilyNetwork({this.role = 'member', this.contextUnavailable = false});

  final String role;
  bool contextUnavailable;
  bool pointsUnavailable = false;
  String choreStatus = 'open';
  String schoolStatus = 'redo';
  final writes = <(String, Map<String, dynamic>)>[];

  Map<String, dynamic> get _space => {
    'modules': [
      {
        'key': 'chores',
        'items': [
          {
            'id': 'chore',
            'title': 'Wash plates',
            'owner': 'Ada',
            'member_id': 'child',
            'status': choreStatus,
            'count': 10,
          },
          {
            'id': 'sibling-chore',
            'title': 'Sibling chore',
            'owner': 'Ada',
            'member_id': 'sibling',
          },
          {'id': 'name-only', 'title': 'Name-only chore', 'owner': 'Ada'},
        ],
      },
    ],
  };

  Map<String, dynamic> get _school => {
    'id': 'school',
    'kind': 'assignment',
    'title': 'Draw a map',
    'child': {'id': 'child', 'first_name': 'Ada'},
    'can_mark_done': true,
    'status': schoolStatus,
    'feedback': 'Label the rivers.',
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
    expect(withToken, isTrue);
    if (path == '/people/my-context/family/' && contextUnavailable) {
      return ApiResponse.error(
        'unavailable',
        failureType: NetworkFailureType.server,
      );
    }
    if (path == '/home/get-family/family/' && pointsUnavailable) {
      return ApiResponse.error(
        'unavailable',
        failureType: NetworkFailureType.server,
      );
    }
    final body = switch (path) {
      '/people/my-context/family/' => {'role': role},
      '/home/get-space/family/' => _space,
      '/home/get-family/family/' => {
        'points': [
          {'user_id': 'child', 'points': 35},
          {'user_id': 'sibling', 'points': 800},
        ],
        'rewards': [
          {'id': 'reward', 'name': 'Ice cream outing', 'cost': 100},
        ],
      },
      '/school/list-items/family/' => [
        _school,
        {
          'id': 'sibling-school',
          'title': 'Sibling assignment',
          'child': 'sibling',
        },
        {'id': 'whole-family', 'title': 'Whole-family reminder', 'child': null},
      ],
      _ => <String, dynamic>{},
    };
    return ApiResponse.success(body as T);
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
    expect(withToken, isTrue);
    final payload = data as Map<String, dynamic>;
    writes.add((path, payload));
    switch (path) {
      case '/home/space-action/family/':
        choreStatus = payload['status'] as String;
        return ApiResponse.success(_space as T);
      case '/school/item-action/family/':
        schoolStatus = 'done';
        return ApiResponse.success(_school as T);
      default:
        throw StateError('Unexpected request $path');
    }
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
