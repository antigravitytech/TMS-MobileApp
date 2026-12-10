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
import 'package:sabi_pipu_tms/modules/family/application/family_home_actions.dart';
import 'package:sabi_pipu_tms/modules/family/application/family_quick_add.dart';
import 'package:sabi_pipu_tms/modules/family/data/family_home_api.dart';
import 'package:sabi_pipu_tms/modules/family/data/family_home_view.dart';
import 'package:sabi_pipu_tms/modules/home/application/live_home.dart';
import 'package:sabi_pipu_tms/router/router_config.dart';
import 'package:sabi_pipu_tms/router/tms_routes.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/english_catalog.dart';

part 'family_home_fixture.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final workspace = AccountWorkspace.fromJson({
    'id': 'family',
    'name': 'Fixture family',
    'kind': 'family',
    'approval_status': 'approved',
  });
  late EnglishCatalog catalog;
  late _Transport api;
  late ProviderContainer c;

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await EasyLocalization.ensureInitialized();
    catalog = await EnglishCatalog.preload();
  });

  setUp(() {
    api = _Transport();
    c = ProviderContainer.test(
      overrides: [
        environmentProvider.overrideWithValue(
          const AppEnvironment(source: DataSource.live),
        ),
        accountWorkspacesProvider.overrideWith((_) async => [workspace]),
        networkCallsRepositoryProvider.overrideWithValue(api),
      ],
    );
    c
        .read(accountSessionProvider.notifier)
        .update(
          const Account(
            id: 'parent',
            email: 'fixture@example.test',
            firstName: 'Ada',
            lastName: 'Fixture',
            verified: true,
          ),
        );
  });

  Future<FamilyHomeActions> prepare() async {
    c.listen(liveHomeProvider(workspace), (_, _) {});
    c.listen(familyHomeMembersProvider(workspace.id), (_, _) {});
    c.listen(familyHomeActionsProvider(workspace), (_, _) {});
    await c.read(accountWorkspacesProvider.future);
    await c.read(liveHomeProvider(workspace).future);
    await c.read(familyHomeMembersProvider(workspace.id).future);
    return c.read(familyHomeActionsProvider(workspace).notifier);
  }

  test('all six quick-add choices write to the owning API', () async {
    final actions = await prepare();
    final due = DateTime.now().add(const Duration(days: 3));
    for (final draft in [
      const FamilyQuickDraft(
        kind: FamilyQuickKind.chore,
        title: 'Tidy room',
        personId: 'member-child',
        number: '10',
      ),
      const FamilyQuickDraft(
        kind: FamilyQuickKind.errand,
        title: 'Market run',
        personId: 'setup-0',
        number: '1500.25',
      ),
      FamilyQuickDraft(
        kind: FamilyQuickKind.bill,
        title: 'Electricity',
        number: '125.50',
        date: due,
      ),
      const FamilyQuickDraft(
        kind: FamilyQuickKind.shopping,
        title: 'Rice',
        number: '2',
        store: 'Market',
        category: 'Pantry',
      ),
      const FamilyQuickDraft(
        kind: FamilyQuickKind.school,
        title: 'Spelling',
        personId: 'member-child',
      ),
      FamilyQuickDraft(
        kind: FamilyQuickKind.task,
        title: 'Make a call',
        personId: 'member-child',
        date: due,
      ),
    ]) {
      await actions.create(draft);
    }

    expect(api.writes.map((write) => write.$1), [
      '/home/space-action/family/',
      '/home/family-action/family/',
      '/home/space-action/family/',
      '/home/space-action/family/',
      '/school/save-item/family/',
      '/task/create-task/family/',
    ]);
    final day = DateTime.now().toIso8601String().split('T').first;
    final dueDay = due.toIso8601String().split('T').first;
    expect(api.writes.map((write) => write.$2), [
      {
        'module': 'chores',
        'action': 'add',
        'fields': {
          'title': 'Tidy room',
          'owner': 'Jo Fixture',
          'member': 'child',
          'due': day,
          'count': 10,
        },
      },
      {
        'action': 'add_errand',
        'title': 'Market run',
        'who': 'Mo',
        'issued': '1500.25',
      },
      {
        'module': 'bills',
        'action': 'add',
        'fields': {
          'title': 'Electricity',
          'amount': '125.50',
          'paid': '0.00',
          'due': dueDay,
        },
      },
      {
        'module': 'shopping',
        'action': 'add',
        'fields': {
          'title': 'Rice',
          'count': 2,
          'where': 'Market',
          'group': 'Pantry',
        },
      },
      {
        'id': null,
        'kind': 'assignment',
        'title': 'Spelling',
        'child_id': 'child',
        'subject': null,
        'due': null,
        'time': null,
        'place': null,
        'amount': null,
        'checker_id': null,
        'note': null,
      },
      {
        'title': 'Make a call',
        'type': 'standalone',
        'assignee_ids': ['child'],
        'priority': 'medium',
        'visibility': 'confidential',
        'due_date': dueDay,
      },
    ]);
    await expectLater(
      actions.create(
        const FamilyQuickDraft(
          kind: FamilyQuickKind.task,
          title: 'Wrong person',
          personId: 'setup-0',
        ),
      ),
      throwsA(FamilyQuickInputError.person),
    );
    expect(api.writes, hasLength(6));
  });

  test(
    'Home writes target the current visitor, review, bill, errand and account',
    () async {
      final actions = await prepare();
      FamilyHomeView view() {
        final home = c.read(liveHomeProvider(workspace)).requireValue;
        return FamilyHomeView(home.data, home.space!, DateTime.now());
      }

      expect(view().attentionCount, 4);
      expect(view().upcoming.map((row) => row.title), ['School trip']);
      await actions.decideVisitor('visitor', allow: false);
      await actions.checkSchool('school');
      expect(await actions.payBill('bill', 1000), isTrue);
      await actions.settleErrand('errand');
      await actions.award('member-child', '8');
      expect(view().visitor, isNull);
      expect(view().reviews, isEmpty);
      expect(view().billsDue.single.outstanding, 4000);
      expect(view().errands.single.flagged, isTrue);
      expect(api.writes.map((write) => write.$2), [
        {'action': 'visitor', 'decision': 'wait', 'visitor_id': 'visitor'},
        {'id': 'school', 'action': 'check', 'note': null},
        {'module': 'bills', 'action': 'pay', 'item': 'bill', 'amount': '10.00'},
        {'action': 'change_received', 'errand_id': 'errand'},
        {'action': 'award_points', 'user_id': 'child', 'amount': 8},
      ]);
      api.role = 'member';
      await c.refresh(liveHomeProvider(workspace).future).then<void>((_) {});
      await expectLater(
        actions.award('member-child', '1'),
        throwsA(isA<AccountFailure>()),
      );
      expect(api.writes, hasLength(5));
    },
  );

  testWidgets(
    'Quick add opens from Family Home and keeps a failed shopping draft',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 844);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: c,
          child: TmsApp(assetLoader: catalog),
        ),
      );
      await tester.pump();
      final router = c.read(routerConfigProvider);
      await router.replaceAll([NamedRoute(TmsRoute.home.name)]);
      await tester.pumpAndSettle();
      expect(find.text('Gate guest'), findsOneWidget);
      await tester.tap(find.byTooltip('Quick add'));
      await tester.pumpAndSettle();
      final choice = find.text('Add to shopping');
      await tester.ensureVisible(choice);
      await tester.tap(choice);
      await tester.pumpAndSettle();
      expect(router.current.path, TmsRoute.familyTask.path);
      await tester.enterText(find.byType(TextField).first, 'Tomatoes');
      api.failNext = true;
      await tester.tap(find.widgetWithText(FilledButton, 'Save'));
      await tester.pumpAndSettle();
      expect(
        find.text('Please check your input and try again.'),
        findsOneWidget,
      );
      expect(find.text('Tomatoes'), findsOneWidget);
      expect(router.current.path, TmsRoute.familyTask.path);
      await tester.tap(find.widgetWithText(FilledButton, 'Save'));
      await tester.pumpAndSettle();
      expect(router.currentPath, TmsRoute.home.path);
      expect(find.text('Tomatoes'), findsOneWidget);
    },
  );

  testWidgets('Family Home header opens the profile and search', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: c,
        child: TmsApp(assetLoader: catalog),
      ),
    );
    await tester.pump();
    final router = c.read(routerConfigProvider);
    await router.replaceAll([NamedRoute(TmsRoute.home.name)]);
    await tester.pumpAndSettle();

    // Calendar takes School's place beside Add a task, New plan and Shopping.
    expect(find.text('Calendar'), findsOneWidget);
    expect(find.byTooltip('Your account'), findsNothing);

    await tester.tap(find.byTooltip('Search'));
    await tester.pumpAndSettle();
    expect(router.current.path, TmsRoute.search.path);

    await router.replaceAll([NamedRoute(TmsRoute.home.name)]);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Fixture family'));
    await tester.pumpAndSettle();
    expect(router.current.path, TmsRoute.profile.path);
  });
}
