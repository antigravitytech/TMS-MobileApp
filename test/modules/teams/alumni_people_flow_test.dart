import 'package:auto_route/auto_route.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sabi_pipu_tms/app/tms_app.dart';
import 'package:sabi_pipu_tms/modules/admin/application/admin_controller.dart';
import 'package:sabi_pipu_tms/modules/admin/data/admin_repository.dart';
import 'package:sabi_pipu_tms/modules/admin/data/mock_admin_repository.dart';
import 'package:sabi_pipu_tms/modules/admin/domain/admin.dart';
import 'package:sabi_pipu_tms/modules/teams/application/teams_controller.dart';
import 'package:sabi_pipu_tms/modules/workspace/application/active_workspace_kind.dart';
import 'package:sabi_pipu_tms/modules/workspace/domain/workspace_kind.dart';
import 'package:sabi_pipu_tms/router/router_config.dart';
import 'package:sabi_pipu_tms/router/tms_routes.dart';
import 'package:sabi_pipu_tms/shared/widgets/tms_member_picker.dart';
import 'package:sabi_pipu_tms/shared/widgets/tms_text_field.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/english_catalog.dart';

/// The alumni "people" pages in mock mode: their titles, New team on
/// Alumni & committees, and Edit details with the Unmapped filter on
/// Exco & roles.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late EnglishCatalog catalog;

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await EasyLocalization.ensureInitialized();
    catalog = await EnglishCatalog.preload();
  });

  Future<ProviderContainer> open(
    WidgetTester tester,
    TmsRoute route, {
    WorkspaceKind kind = WorkspaceKind.alumni,
  }) async {
    await tester.binding.setSurfaceSize(const Size(430, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final container = ProviderContainer.test(
      overrides: [
        activeWorkspaceKindProvider.overrideWithValue(kind),
        adminKindProvider.overrideWithValue(kind),
        // The Business seed: Chioma (me, admin) and her reports.
        adminRepositoryProvider.overrideWithValue(
          MockAdminRepository(MockAdminStore(), me: 'Chioma Okafor'),
        ),
      ],
    );
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: TmsApp(assetLoader: catalog),
      ),
    );
    await tester.pump();
    await container.read(routerConfigProvider).replaceAll([
      NamedRoute(route.name),
    ]);
    await tester.pumpAndSettle();
    return container;
  }

  /// The text box of the form field labelled [label].
  Finder field(String label) => find.descendant(
    of: find.byWidgetPredicate((w) => w is TmsTextField && w.label == label),
    matching: find.byType(EditableText),
  );

  /// Unmounts the app and lets toasts and timers run out.
  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 10));
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  testWidgets('pages take the workspace words; Business keeps its own', (
    tester,
  ) async {
    for (final (route, alumni, business) in [
      (TmsRoute.teams, 'Alumni & committees', 'Teams'),
      (TmsRoute.projects, 'Events & projects', 'Projects'),
      (TmsRoute.performance, 'Volunteer activity', 'Performance'),
      (TmsRoute.members, 'Exco & roles', null),
    ]) {
      await open(tester, route);
      expect(find.text(alumni), findsWidgets, reason: route.name);
      if (business == null) continue;
      await open(tester, route, kind: WorkspaceKind.business);
      expect(find.text(business), findsWidgets, reason: route.name);
      expect(find.text(alumni), findsNothing, reason: route.name);
    }
    await close(tester);
  });

  testWidgets('New team needs a name, then opens the new team', (tester) async {
    final container = await open(tester, TmsRoute.teams);
    await tap(tester, find.byTooltip('New team'));
    expect(field('Team name'), findsOneWidget);
    // The lead defaults to me.
    expect(find.text('Chioma Okafor'), findsWidgets);

    await tap(tester, find.text('Create team'));
    expect(find.text('Give the team a name.'), findsOneWidget);

    await tester.enterText(field('Team name'), 'Welfare');
    await tester.enterText(field('Lanes'), 'Visits');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(find.text('Visits'), findsOneWidget);

    await tap(tester, find.text('Create team'));
    expect(field('Team name'), findsNothing);
    expect(find.text('Welfare'), findsWidgets);
    final teams = await container.read(teamsProvider.future);
    final made = teams.teams.singleWhere((t) => t.name == 'Welfare');
    expect(made.lead, 'Chioma Okafor');
    await close(tester);
  });

  testWidgets('Edit details saves; clearing the manager makes them unmapped', (
    tester,
  ) async {
    final container = await open(tester, TmsRoute.members);
    final unmapped = find.textContaining('Unmapped');
    expect(unmapped, findsOneWidget);
    final before = (await container.read(
      membersProvider.future,
    )).where((m) => m.unmapped).length;

    await tap(tester, find.text('Tunde Bakare'));
    await tap(tester, find.text('Edit details'));
    expect(find.text('Work email'), findsOneWidget);

    await tester.enterText(field('Job title'), 'Treasurer');
    await tester.enterText(field('Location'), 'Lagos');
    // A blank first name is refused.
    final first = field('First name');
    await tester.enterText(first, ' ');
    await tap(tester, find.text('Save changes'));
    expect(find.text('Enter a first name.'), findsOneWidget);
    await tester.enterText(first, 'Tunde');

    // Reports to: clear the manager in the picker.
    await tap(tester, find.byType(TmsMemberPicker));
    expect(find.byTooltip('Clear'), findsOneWidget, reason: 'Chioma is set');
    await tap(tester, find.byTooltip('Clear'));
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tap(tester, find.text('Save changes'));

    expect(find.text('Profile saved.'), findsOneWidget);
    final tunde = (await container.read(
      membersProvider.future,
    )).singleWhere((m) => m.name == 'Tunde Bakare');
    expect(tunde.jobTitle, 'Treasurer');
    expect(tunde.location, 'Lagos');
    expect(tunde.reportsTo, isEmpty);
    expect(tunde.unmapped, isTrue);
    expect(
      (await container.read(
        membersProvider.future,
      )).where((m) => m.unmapped).length,
      before + 1,
    );
    // The sheet now shows the new title and the missing manager.
    expect(find.text('Treasurer'), findsWidgets);
    expect(find.text('Not set'), findsOneWidget);
    await close(tester);
  });

  test('Unmapped counts members only', () {
    const m = WorkspaceMember(
      id: 'x',
      name: 'X',
      email: 'x@acme.co',
      role: MemberRole.member,
      status: MemberStatus.suspended,
    );
    expect(m.unmapped, isFalse);
  });
}
