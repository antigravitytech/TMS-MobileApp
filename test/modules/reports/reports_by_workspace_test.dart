import 'package:auto_route/auto_route.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sabi_pipu_tms/app/tms_app.dart';
import 'package:sabi_pipu_tms/modules/reports/application/reports_controller.dart';
import 'package:sabi_pipu_tms/modules/rewards/application/rewards_controller.dart';
import 'package:sabi_pipu_tms/modules/workspace/application/active_workspace_kind.dart';
import 'package:sabi_pipu_tms/modules/workspace/domain/workspace_kind.dart';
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

  const board = RewardsView(
    [
      BoardPerson(
        name: 'Tobi',
        role: 'child',
        points: 165,
        choresDone: 1,
        choresTotal: 2,
        schoolDone: 1,
        schoolTotal: 4,
      ),
      BoardPerson(
        name: 'Ada',
        role: 'child',
        points: 40,
        choresDone: 0,
        choresTotal: 0,
        schoolDone: 0,
        schoolTotal: 0,
      ),
    ],
    BoardStats(1, 1, 1, 0),
    [],
    165,
  );

  Future<void> open(
    WidgetTester tester,
    WorkspaceKind kind, {
    TmsRoute route = TmsRoute.reports,
  }) async {
    await tester.binding.setSurfaceSize(const Size(430, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final container = ProviderContainer.test(
      overrides: [
        activeWorkspaceKindProvider.overrideWithValue(kind),
        teamReportsProvider.overrideWith((ref) async => null),
        rewardsViewProvider.overrideWith((ref, id) => board),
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
    await tester.pump(const Duration(seconds: 1));
  }

  Future<void> openSummaries(WidgetTester tester, String tab) async {
    await tester.tap(find.text(tab));
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
  }

  testWidgets('Family reports read Family summaries', (tester) async {
    await open(tester, WorkspaceKind.family);
    expect(find.text('Reports'), findsOneWidget);
    expect(find.text('Team summaries'), findsNothing);
    await openSummaries(tester, 'Family summaries');
    expect(
      find.text('There are no family summaries to show yet.'),
      findsOneWidget,
    );
  });

  testWidgets('Business reports keep Team summaries', (tester) async {
    await open(tester, WorkspaceKind.business);
    expect(find.text('Family summaries'), findsNothing);
    await openSummaries(tester, 'Team summaries');
    expect(
      find.text('There are no team summaries to show yet.'),
      findsOneWidget,
    );
  });

  testWidgets('Family performance is How everyone is doing', (tester) async {
    await open(tester, WorkspaceKind.family, route: TmsRoute.performance);
    expect(find.text('How everyone is doing'), findsOneWidget);
    expect(find.text('Points board'), findsOneWidget);
    expect(find.text('Chores done'), findsOneWidget);
    final pointsBoard = find
        .ancestor(of: find.text('Points board'), matching: find.byType(Column))
        .first;
    expect(
      find.descendant(of: pointsBoard, matching: find.text('165')),
      findsOneWidget,
    );
    expect(find.text('Export appraisal'), findsNothing);
  });

  testWidgets('Business performance keeps the work metrics', (tester) async {
    await open(tester, WorkspaceKind.business, route: TmsRoute.performance);
    expect(find.text('How everyone is doing'), findsNothing);
    expect(find.text('Points board'), findsNothing);
  });
}
