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
import 'package:sabi_pipu_tms/modules/workspace/domain/workspace_kind.dart';
import 'package:sabi_pipu_tms/router/router_config.dart';
import 'package:sabi_pipu_tms/router/tms_routes.dart';
import 'package:sabi_pipu_tms/shared/design/design_widgets.dart';
import 'package:sabi_pipu_tms/shared/widgets/tms_button.dart';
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
    'writes the web’s meeting and action fields and refreshes Home',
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
          const CommitteeDraft(section: WorkspaceSection.meetings, title: 'X'),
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
          'lead': 'Jo',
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
      expect((meeting.group, meeting.person), ('Board room', 'Jo'));

      await board.add(
        CommitteeDraft(
          section: WorkspaceSection.actions,
          title: 'Update estimates',
          date: DateTime(2026, 12, 8),
          owner: 'u-jo',
        ),
      );
      expect(transport.writes.last, {
        'module': 'actions',
        'action': 'add',
        'fields': {
          'title': 'Update estimates',
          'due': '2026-12-08',
          'owner': 'u-jo',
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

  testWidgets('Home shows the term, figures and summaries; an action item '
      'goes to a member and can be removed', (tester) async {
    final today = DateUtils.dateOnly(DateTime.now());
    transport.headline['date'] = DateFormat(
      'yyyy-MM-dd',
    ).format(today.add(const Duration(days: 62)));
    final tap = await _start(tester, container, catalog);
    final router = container.read(routerConfigProvider);

    expect(find.text('62'), findsOneWidget);
    expect(find.text('Term ends'), findsOneWidget);
    expect(find.textContaining('· 6 members'), findsOneWidget);
    expect(find.text('Review meeting · 17:00'), findsOneWidget);
    expect(find.text('Open action items'), findsOneWidget);
    expect(find.text('Posted minutes'), findsOneWidget);
    expect(find.text('3 of 6 members sent today’s summary'), findsOneWidget);
    // The header and bar match the other Specials.
    for (final label in ['My tasks', 'Chat', 'Review', 'More']) {
      expect(find.text(label), findsOneWidget);
    }
    expect(find.byTooltip('Search'), findsOneWidget);

    await tap(find.byTooltip('Quick add'));
    for (final action in [
      'Schedule meeting',
      'Action item',
      'Take minutes',
      'Put to a vote',
      'Message',
      'New task',
    ]) {
      expect(find.text(action), findsOneWidget);
    }
    await tap(find.text('Action item'));
    final save = find.widgetWithText(TmsButton, 'Add action item');
    await tap(save);
    expect(find.text('Enter a title.'), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, 'Book a room');
    await tap(find.text('Pick someone'));
    await tap(find.text('Chinwe Eze'));
    transport.failNext = true;
    await tap(save);
    expect(find.text('Book a room'), findsOneWidget);
    expect(find.text('Please check your input and try again.'), findsOneWidget);
    await tap(save);
    expect(transport.writes.last, {
      'module': 'actions',
      'action': 'add',
      'fields': {'title': 'Book a room', 'owner': 'u-chinwe'},
    });
    expect(save, findsNothing);
    expect(find.text('1'), findsOneWidget);

    await tap(find.text('Open action items'));
    expect(router.current.path, TmsRoute.workspacePlan.path);
    expect(find.text('Book a room'), findsOneWidget);
    expect(find.text('Owner: Chinwe Eze'), findsOneWidget);
    await tap(find.byTooltip('Remove'));
    await tap(find.text('Remove').last);
    expect(find.text('Book a room'), findsNothing);
    expect(transport.writes.last['action'], 'remove');

    // Meetings: upcoming with the agenda as tags, then past ones.
    await tap(find.text('Meetings').first);
    expect(find.text('UPCOMING · 1'), findsOneWidget);
    expect(find.text('PAST'), findsOneWidget);
    expect(find.text('Kick-off'), findsOneWidget);
    expect(find.textContaining('Parish hall · Chair: Ngozi'), findsOneWidget);
    expect(find.text('Budget'), findsOneWidget);
    expect(find.text('Venue'), findsOneWidget);
    await tap(find.widgetWithText(DesignButton, 'Schedule meeting'));
    await tester.enterText(find.byType(TextField).first, 'Planning');
    await tap(find.widgetWithText(TmsButton, 'Schedule meeting'));
    expect(transport.writes.last, {
      'module': 'meetings',
      'action': 'add',
      'fields': {
        'title': 'Planning',
        'date': DateFormat('yyyy-MM-dd').format(today),
      },
    });
    expect(find.text('UPCOMING · 2'), findsOneWidget);
    expect(find.text('Soon'), findsOneWidget);

    // Overview is Home.
    await tap(find.text('Overview'));
    expect(router.currentPath, TmsRoute.home.path);
    await _finish(tester, container);
  });

  _registerDiscussionChecks(() => container, () => transport, () => catalog);
}

/// Opens Home on the committee and returns a tap that settles.
Future<Future<void> Function(Finder)> _start(
  WidgetTester tester,
  ProviderContainer container,
  EnglishCatalog catalog,
) async {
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
  await container.read(routerConfigProvider).replaceAll([
    NamedRoute(TmsRoute.home.name),
  ]);
  await tester.pumpAndSettle();
  return (finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  };
}

Future<void> _finish(WidgetTester tester, ProviderContainer container) async {
  await tester.pumpWidget(const SizedBox());
  container.dispose();
}
