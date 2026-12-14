import 'package:dio/dio.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sabi_pipu_tms/shared/kit/kit_controls.dart';
import 'package:sabi_pipu_tms/app/tms_app.dart';
import 'package:sabi_pipu_tms/core/config/environment.dart';
import 'package:sabi_pipu_tms/core/network/api_response.dart';
import 'package:sabi_pipu_tms/core/network/network_calls_repository.dart';
import 'package:sabi_pipu_tms/modules/authentication/application/account_session.dart';
import 'package:sabi_pipu_tms/modules/authentication/data/auth_repository.dart';
import 'package:sabi_pipu_tms/modules/authentication/domain/account.dart';
import 'package:sabi_pipu_tms/modules/authentication/presentation/splash_screen.dart';
import 'package:sabi_pipu_tms/modules/club/application/club_space.dart';
import 'package:sabi_pipu_tms/modules/club/domain/club_attendance_mark.dart';
import 'package:sabi_pipu_tms/modules/home/application/live_home.dart';
import 'package:sabi_pipu_tms/modules/individual/presentation/widgets/individual_home_widgets.dart';
import 'package:sabi_pipu_tms/modules/specials/domain/special_schedule_draft.dart';
import 'package:sabi_pipu_tms/modules/workspace/domain/workspace_kind.dart';
import 'package:sabi_pipu_tms/router/router_config.dart';
import 'package:sabi_pipu_tms/router/tms_routes.dart';
import 'package:sabi_pipu_tms/shared/widgets/tms_button.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/english_catalog.dart';

part 'club_space_transport.dart';
part 'club_fee_cases.dart';
part 'club_notice_cases.dart';
part 'club_attendance_cases.dart';

final _club = AccountWorkspace.fromJson({
  'id': 'club',
  'kind': 'specials',
  'subtype': 'club',
  'name': 'Fixture club',
  'approval_status': 'approved',
});

const _member = Account(
  id: 'member',
  email: 'club@example.test',
  firstName: 'Fixture',
  lastName: 'Member',
  verified: true,
);

class _ClubAuth extends MockAuthRepository {
  const _ClubAuth();

  @override
  Future<Account?> restore() async => _member;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late EnglishCatalog catalog;
  late _SpaceTransport transport;
  late ProviderContainer container;
  final provider = clubSpaceProvider(_club.id);

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await EasyLocalization.ensureInitialized();
    catalog = await EnglishCatalog.preload();
  });

  setUp(() {
    transport = _SpaceTransport();
    container = ProviderContainer.test(
      overrides: [
        environmentProvider.overrideWithValue(
          const AppEnvironment(source: DataSource.live),
        ),
        authRepositoryProvider.overrideWithValue(const _ClubAuth()),
        accountWorkspacesProvider.overrideWith((_) async => [_club]),
        networkCallsRepositoryProvider.overrideWithValue(transport),
      ],
    );
    container.read(accountSessionProvider.notifier).update(_member);
  });

  test('writes the web’s session fields and removes a session', () async {
    container.listen(accountWorkspacesProvider, (_, _) {});
    await container.read(accountWorkspacesProvider.future);
    container.listen(provider, (_, _) {});
    await container.read(provider.future);
    final actions = container.read(provider.notifier);
    await expectLater(
      actions.add(const SpecialScheduleDraft(title: 'No date')),
      throwsA(ClubSessionInputError.date),
    );
    expect(transport.writes, isEmpty);

    await actions.add(
      SpecialScheduleDraft(
        title: ' Evening training ',
        date: DateTime(2026, 12, 9),
        time: '18:30',
        venue: ' Pitch 2 ',
        lead: ' Jo ',
        note: 'Bring both kits.',
      ),
    );
    expect(transport.writes.last, {
      'module': 'sessions',
      'action': 'add',
      'fields': {
        'title': 'Evening training',
        'date': '2026-12-09',
        'time': '18:30',
        'where': 'Pitch 2',
        'lead': 'Jo',
        'note': 'Bring both kits.',
      },
    });
    final created = container
        .read(provider)
        .requireValue
        .workspace
        .items(WorkspaceSection.sessions)
        .last;
    expect(
      (created.date, created.group, created.person),
      (DateTime(2026, 12, 9, 18, 30), 'Pitch 2', 'Jo'),
    );

    await actions.remove(created);
    expect(transport.writes.last, {
      'module': 'sessions',
      'action': 'remove',
      'item': created.id,
    });
    expect(
      container
          .read(provider)
          .requireValue
          .workspace
          .items(WorkspaceSection.sessions)
          .single
          .id,
      'next',
    );
  });

  testWidgets('Home shows the season, figures and summaries; a session '
      'from Quick add lands on Sessions', (tester) async {
    final today = DateUtils.dateOnly(DateTime.now());
    transport.headline['date'] = DateFormat(
      'yyyy-MM-dd',
    ).format(today.add(const Duration(days: 14)));
    final tap = await _startHome(tester, container, catalog);
    final router = container.read(routerConfigProvider);

    expect(find.text('14'), findsOneWidget);
    expect(find.text('Season opener'), findsOneWidget);
    expect(find.textContaining('· 32 members'), findsOneWidget);
    expect(find.text('Future training · 07:00'), findsOneWidget);
    expect(find.text('Coming next session'), findsOneWidget);
    expect(find.text('No notices yet'), findsOneWidget);
    expect(find.text('3 of 6 officials sent today’s summary'), findsOneWidget);
    for (final label in ['My tasks', 'Chat', 'Review', 'More']) {
      expect(find.text(label), findsOneWidget);
    }
    expect(find.byTooltip('Search'), findsOneWidget);

    await tap(find.byTooltip('Quick add'));
    expect(find.text('play'), findsOneWidget);
    for (final action in [
      'Take attendance',
      'Record a fee',
      'Add session',
      'Post notice',
      'Message',
      'New task',
    ]) {
      expect(find.text(action), findsOneWidget);
    }
    await tap(find.text('Add session'));
    final save = find.widgetWithText(TmsButton, 'Add session');
    await tap(save);
    expect(find.text('Enter a session title.'), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, 'Evening drill');
    await tester.enterText(find.byType(TextField).at(2), 'Coach Femi');
    transport.failNext = true;
    await tap(save);
    expect(find.text('Evening drill'), findsOneWidget);
    expect(find.text('Please check your input and try again.'), findsOneWidget);
    await tap(save);
    expect(transport.writes.last, {
      'module': 'sessions',
      'action': 'add',
      'fields': {
        'title': 'Evening drill',
        'date': DateFormat('yyyy-MM-dd').format(today),
        'lead': 'Coach Femi',
      },
    });
    expect(save, findsNothing);
    expect(find.text('Session added'), findsOneWidget);

    // Today's session is next now.
    await tap(find.text('Evening drill'));
    expect(router.current.path, TmsRoute.workspacePlan.path);
    expect(find.text('UPCOMING · 2'), findsOneWidget);
    expect(find.text('Soon'), findsOneWidget);
    expect(find.textContaining('Coach: Coach Femi'), findsOneWidget);
    await tap(find.byTooltip('Remove').first);
    await tap(find.text('Remove').last);
    expect(transport.writes.last['action'], 'remove');
    expect(find.text('Evening drill'), findsNothing);

    await tap(find.text('Overview'));
    expect(router.currentPath, TmsRoute.home.path);
    expect(find.text('Future training · 07:00'), findsOneWidget);
  });
  _testFees(() => (container, transport, catalog));
  _testNotices(() => (container, transport, catalog));
  _testAttendance(() => (container, transport, catalog));
}

/// Opens Home on the club and returns a tap that scrolls to its target
/// and settles.
Future<Future<void> Function(Finder)> _startHome(
  WidgetTester tester,
  ProviderContainer container,
  EnglishCatalog catalog,
) async {
  if (tester.binding is AutomatedTestWidgetsFlutterBinding) {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
  } else {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
  }
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: TmsApp(assetLoader: catalog),
    ),
  );
  await tester.pump();
  final splash = find.byType(SplashScreen);
  for (var attempt = 0; attempt < 20 && splash.evaluate().isEmpty; attempt++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
  await tester.tap(splash);
  await tester.pumpAndSettle();
  final dashboard = container.read(liveHomeProvider(_club));
  expect(
    dashboard.hasError,
    isFalse,
    reason: '${dashboard.error}\n${dashboard.stackTrace}',
  );
  return (finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  };
}
