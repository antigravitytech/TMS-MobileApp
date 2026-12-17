import 'dart:async';

import 'package:auto_route/auto_route.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sabi_pipu_tms/app/tms_app.dart';
import 'package:sabi_pipu_tms/modules/family/data/family_reference.dart';
import 'package:sabi_pipu_tms/modules/family_plans/application/new_family_plan.dart';
import 'package:sabi_pipu_tms/modules/projects/application/new_project_controller.dart';
import 'package:sabi_pipu_tms/modules/workspace/application/local_workspaces.dart';
import 'package:sabi_pipu_tms/modules/workspace/data/local_workspace_store.dart';
import 'package:sabi_pipu_tms/modules/workspace/domain/local_workspace.dart';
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

  Future<ProviderContainer> open(
    WidgetTester tester, {
    bool fromPlans = false,
  }) async {
    await tester.binding.setSurfaceSize(const Size(430, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.runAsync(() async {
      SharedPreferences.setMockInitialValues({});
      await LocalWorkspaceStore(await SharedPreferences.getInstance()).save(
        WorkspaceDirectory(activeId: 'family', workspaces: [familyReference()]),
      );
    });
    final container = ProviderContainer.test();
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: TmsApp(assetLoader: catalog),
      ),
    );
    await tester.pump();
    await tester.runAsync(() => container.read(localWorkspacesProvider.future));
    final router = container.read(routerConfigProvider);
    if (fromPlans) {
      await router.replaceAll([
        NamedRoute(
          TmsRoute.workspacePlan.name,
          queryParams: const {'section': 'plans'},
        ),
      ]);
      await tester.pumpAndSettle();
    }
    final form = NamedRoute(
      TmsRoute.newFamilyPlan.name,
      queryParams: const {'workspace': 'family', 'template': 'birthday'},
    );
    if (fromPlans) {
      unawaited(router.push(form));
    } else {
      await router.replaceAll([form]);
    }
    await tester.pumpAndSettle();
    return container;
  }

  testWidgets('Intermediate shows stages with days and owners', (tester) async {
    final container = await open(tester);
    expect(find.text('New family plan'), findsOneWidget);
    expect(find.text('Birthday party'), findsWidgets);
    expect(find.text('One checklist. Done in seconds.'), findsOneWidget);

    await tester.tap(find.text('Intermediate'));
    await tester.pumpAndSettle();
    expect(
      find.text('Steps in stages, with who does what and how long.'),
      findsOneWidget,
    );
    await tester.scrollUntilVisible(
      find.text('Guest list'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Guests invited'), findsOneWidget);
    final form = container.read(newFamilyPlanProvider('family'));
    final first = form.steps.first;
    final before = first.days;
    final row = find.ancestor(
      of: find.text('Guest list'),
      matching: find.byType(Column),
    );
    final more = find.descendant(
      of: row.first,
      matching: find.bySemanticsLabel('One day more'),
    );
    await tester.ensureVisible(more);
    await tester.pumpAndSettle();
    await tester.tap(more);
    await tester.pumpAndSettle();
    expect(
      container.read(newFamilyPlanProvider('family')).steps.first.days,
      before + 1,
    );

    await tester.tap(
      find.descendant(
        of: row.first,
        matching: find.byTooltip('Who does this?'),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Funmi').last);
    await tester.pumpAndSettle();
    expect(
      container.read(newFamilyPlanProvider('family')).steps.first.owner,
      'Funmi',
    );
  });

  testWidgets('Advanced opens the full planner with the template', (
    tester,
  ) async {
    final container = await open(tester);
    await tester.tap(find.text('Advanced'));
    await tester.pumpAndSettle();
    expect(find.text('Create plan'), findsNothing);
    expect(find.text('🧭'), findsOneWidget);
    await tester.tap(find.text('Open the full planner'));
    await tester.pump();
    final router = container.read(routerConfigProvider);
    expect(router.topRoute.name, TmsRoute.newProject.name);
    await tester.pumpAndSettle();
    expect(container.read(newProjectSeedProvider), isNull);
    expect(container.read(newProjectProvider).draft.base?.key, 'birthday');
  });

  testWidgets('creating returns to Family plans, not the first section', (
    tester,
  ) async {
    final container = await open(tester, fromPlans: true);
    final router = container.read(routerConfigProvider);
    expect(router.topRoute.name, TmsRoute.newFamilyPlan.name);
    await tester.tap(find.text('Create plan'));
    // The preview saves to device storage, which needs real time to finish.
    for (var i = 0; i < 10; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.pump(const Duration(seconds: 5));
    expect(router.topRoute.name, TmsRoute.workspacePlan.name);
    expect(find.text('Family plans'), findsOneWidget);
  });
}
