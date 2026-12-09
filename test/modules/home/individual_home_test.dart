import 'package:auto_route/auto_route.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sabi_pipu_tms/app/tms_app.dart';
import 'package:sabi_pipu_tms/core/config/environment.dart';
import 'package:sabi_pipu_tms/modules/authentication/application/account_session.dart';
import 'package:sabi_pipu_tms/modules/authentication/domain/account.dart';
import 'package:sabi_pipu_tms/modules/home/application/live_home.dart';
import 'package:sabi_pipu_tms/modules/home/data/live_home_repository.dart';
import 'package:sabi_pipu_tms/modules/home/data/live_space_projection.dart';
import 'package:sabi_pipu_tms/modules/individual/presentation/widgets/individual_home_parts.dart';
import 'package:sabi_pipu_tms/modules/notifications/application/live_notifications.dart';
import 'package:sabi_pipu_tms/modules/profile/application/profile_controller.dart';
import 'package:sabi_pipu_tms/modules/profile/domain/profile.dart';
import 'package:sabi_pipu_tms/modules/profile/presentation/profile_screen.dart';
import 'package:sabi_pipu_tms/router/router_config.dart';
import 'package:sabi_pipu_tms/router/tms_routes.dart';
import 'package:sabi_pipu_tms/shared/design/design_tokens.dart';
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
    'live Individual Home shows real rhythm; its name opens My profile',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final workspace = AccountWorkspace.fromJson({
        'id': 'solo',
        'name': 'Fixture Studio',
        'kind': 'individual',
        'approval_status': 'approved',
      });
      final data = LiveHomeData(workspace, {}, {});
      final today = profileCalendarDay(DateTime.now());
      final monday = today.subtract(Duration(days: today.weekday - 1));
      final container = ProviderContainer.test(
        overrides: [
          environmentProvider.overrideWithValue(
            const AppEnvironment(source: DataSource.live),
          ),
          accountWorkspacesProvider.overrideWith((_) async => [workspace]),
          liveHomeProvider(workspace).overrideWith(
            (_) async => (data: data, space: projectLiveWorkspace(data)),
          ),
          notificationUnreadProvider(workspace.id).overrideWith((_) async => 0),
          profileProvider.overrideWith(_FixtureProfile.new),
          profileStreakHistoryProvider.overrideWith(
            (_) async => [(date: monday, count: 2)],
          ),
        ],
      );
      container
          .read(accountSessionProvider.notifier)
          .update(
            const Account(
              id: 'fixture',
              email: 'kemi@example.test',
              firstName: 'Kemi',
              lastName: 'Ade',
              verified: true,
            ),
          );
      await container.read(accountWorkspacesProvider.future);
      final dashboard = container.listen(
        liveHomeProvider(workspace),
        (_, _) {},
      );
      addTearDown(dashboard.close);
      await container.read(liveHomeProvider(workspace).future);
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

      final greeting = find.descendant(
        of: find.byType(IndividualGreeting),
        matching: find.byType(Text),
      );
      final span = tester.widget<Text>(greeting).textSpan!;
      expect(span.toPlainText(), 'Good morning, Kemi');
      expect(
        (span as TextSpan).children!.first.style!.color,
        tester.element(greeting).lavender,
      );
      expect(find.text('Overview'), findsNothing);
      expect(find.text('Your business'), findsOneWidget);
      expect(
        find.text('Invoices'),
        findsOneWidget,
      ); // Bottom navigation remains.
      await tester.scrollUntilVisible(
        find.text('Invite your team and clients'),
        180,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('2-day approval streak'), findsOneWidget);
      expect(find.text('Level 1 · 360 pts · 135 to level 2'), findsOneWidget);
      expect(find.text('Invite your team and clients'), findsOneWidget);
      final mondayLabel = DateFormat.MMMEd('en').format(monday);
      final cell = find.byTooltip('$mondayLabel · 2 approvals received');
      final tile = tester.widget<Container>(
        find.descendant(of: cell, matching: find.byType(Container)).first,
      );
      expect((tile.decoration! as BoxDecoration).color, DesignColor.green);
      // Search takes the profile's spot; the logo and name open the profile.
      expect(find.byTooltip('Search'), findsOneWidget);
      expect(find.byTooltip('My profile'), findsNothing);
      await tester.scrollUntilVisible(
        find.text('Fixture Studio'),
        -180,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text('Fixture Studio'));
      await tester.pumpAndSettle();
      expect(router.current.path, TmsRoute.profile.path);
      expect(find.byType(ProfileScreen), findsOneWidget);
    },
  );
}

class _FixtureProfile extends ProfileController {
  @override
  Future<ProfileSummary> build() async => const ProfileSummary(
    firstName: 'Kemi',
    lastName: 'Ade',
    jobTitle: '',
    department: '',
    presence: Presence.available,
    role: 'owner',
    lineManager: false,
    projectManager: false,
    teamLead: false,
    reportsTo: null,
    directReports: [],
    directReportCount: 0,
    team: null,
    points: 360,
    level: 1,
    streak: 2,
    pointsToNextLevel: 135,
    earned: {},
  );
}
