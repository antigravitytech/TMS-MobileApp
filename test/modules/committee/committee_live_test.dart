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
import 'package:sabi_pipu_tms/modules/committee/application/committee_board.dart';
import 'package:sabi_pipu_tms/modules/committee/data/committee_repository.dart';
import 'package:sabi_pipu_tms/modules/home/application/live_home.dart';
import 'package:sabi_pipu_tms/modules/specials/presentation/widgets/special_records.dart';
import 'package:sabi_pipu_tms/modules/workspace/domain/workspace_kind.dart';
import 'package:sabi_pipu_tms/router/router_config.dart';
import 'package:sabi_pipu_tms/router/tms_routes.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/english_catalog.dart';

part 'committee_live_fixture.dart';
part 'committee_discussion_checks.dart';

final _workspace = AccountWorkspace.fromJson({
  'id': 'committee',
  'kind': 'specials',
  'subtype': 'committee',
  'name': 'Fixture committee',
  'approval_status': 'approved',
});

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late EnglishCatalog catalog;
  late _CommitteeTransport transport;
  late ProviderContainer container;
  final provider = committeeBoardProvider(_workspace.id);
  final homeProvider = liveHomeProvider(_workspace);

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await EasyLocalization.ensureInitialized();
    catalog = await EnglishCatalog.preload();
  });

  setUp(() {
    transport = _CommitteeTransport();
    container = ProviderContainer.test(
      overrides: [
        environmentProvider.overrideWithValue(
          const AppEnvironment(source: DataSource.live),
        ),
        accountWorkspacesProvider.overrideWith((_) async => [_workspace]),
        networkCallsRepositoryProvider.overrideWithValue(transport),
      ],
    );
    container
        .read(accountSessionProvider.notifier)
        .update(
          const Account(
            id: 'member',
            email: 'committee@example.test',
            firstName: 'Fixture',
            lastName: 'Member',
            verified: true,
          ),
        );
  });

  test(
    'writes documented meeting fields and stages and refreshes Home',
    () async {
      container.listen(accountWorkspacesProvider, (_, _) {});
      await container.read(accountWorkspacesProvider.future);
      container.listen(provider, (_, _) {});
      container.listen(homeProvider, (_, _) {});
      await container.read(provider.future);
      await container.read(homeProvider.future);
      final board = container.read(provider.notifier);

      await expectLater(
        board.add(
          const CommitteeDraft(
            section: WorkspaceSection.meetings,
            title: 'No date',
          ),
        ),
        throwsA(CommitteeInputError.date),
      );
      expect(transport.writes, isEmpty);

      await board.add(
        CommitteeDraft(
          section: WorkspaceSection.meetings,
          title: '  Budget review ',
          date: DateTime(2026, 12, 9),
          time: '17:30',
          venue: ' Board room ',
          owner: 'Jo',
          note: ' Review totals ',
        ),
      );
      expect(transport.writes.last, {
        'module': 'meetings',
        'action': 'add',
        'fields': {
          'title': 'Budget review',
          'date': '2026-12-09',
          'time': '17:30',
          'where': 'Board room',
          'owner': 'Jo',
          'note': 'Review totals',
        },
      });
      final meeting = container
          .read(provider)
          .requireValue
          .workspace
          .items(WorkspaceSection.meetings)
          .last;
      expect(meeting.date, DateTime(2026, 12, 9, 17, 30));
      expect(meeting.group, 'Board room');
      await board.toggleHeld(meeting);
      expect(transport.writes.last, {
        'module': 'meetings',
        'action': 'status',
        'item': meeting.id,
        'status': 'done',
      });
      await board.toggleHeld(meeting);
      expect(transport.writes.last['status'], 'open');

      await board.add(
        CommitteeDraft(
          section: WorkspaceSection.actions,
          title: 'Update estimates',
          date: DateTime(2026, 12, 8),
          owner: 'Jo',
        ),
      );
      expect(transport.writes.last, {
        'module': 'actions',
        'action': 'add',
        'fields': {
          'title': 'Update estimates',
          'due': '2026-12-08',
          'owner': 'Jo',
        },
      });
      final action = container
          .read(provider)
          .requireValue
          .workspace
          .items(WorkspaceSection.actions)
          .single;
      await board.setStage(action, 1);
      expect(transport.writes.last['status'], 'doing');
      await board.setStage(action, 2);
      expect(transport.writes.last['status'], 'done');
      final snapshot = await container.read(homeProvider.future);
      expect(
        snapshot.space!.items(WorkspaceSection.actions).single.status,
        WorkspaceStatus.done,
      );
      await board.remove(action);
      expect(transport.writes.last, {
        'module': 'actions',
        'action': 'remove',
        'item': action.id,
      });
      expect(
        container
            .read(provider)
            .requireValue
            .workspace
            .items(WorkspaceSection.actions),
        isEmpty,
      );
    },
  );

  testWidgets(
    'Home Quick add retains a failed draft and the action list uses server state',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 844);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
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
      expect(find.textContaining('Review meeting'), findsOneWidget);
      expect(find.text('Minutes'), findsOneWidget);
      expect(find.text('Decisions'), findsOneWidget);

      await tester.tap(find.byTooltip('Quick add'));
      await tester.pumpAndSettle();
      expect(find.text('Schedule meeting'), findsOneWidget);
      expect(find.text('Take minutes'), findsOneWidget);
      await tester.tap(find.text('Action item'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, 'Book a room');
      transport.failNext = true;
      final save = find.widgetWithText(FilledButton, 'Save');
      await tester.ensureVisible(save);
      await tester.tap(save);
      await tester.pumpAndSettle();
      expect(find.text('Book a room'), findsOneWidget);
      expect(
        find.text('Please check your input and try again.'),
        findsOneWidget,
      );
      await tester.ensureVisible(save);
      await tester.tap(save);
      await tester.pumpAndSettle();
      expect(find.text('Book a room'), findsNothing);
      expect(find.text('1'), findsOneWidget);

      await tester.tap(find.text('Open action items'));
      await tester.pumpAndSettle();
      expect(router.current.path, TmsRoute.workspacePlan.path);
      expect(find.text('Book a room'), findsOneWidget);
      await tester.tap(find.byTooltip('Remove'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Remove'));
      await tester.pumpAndSettle();
      expect(find.text('Book a room'), findsNothing);
      expect(transport.writes.last['action'], 'remove');
      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      expect(router.currentPath, TmsRoute.home.path);
      expect(find.text('Open action items'), findsOneWidget);
    },
  );
  _registerDiscussionChecks(() => container, () => transport, () => catalog);
}
