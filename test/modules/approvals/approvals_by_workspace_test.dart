import 'package:auto_route/auto_route.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sabi_pipu_tms/app/tms_app.dart';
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

  late ProviderContainer container;

  Future<void> open(WidgetTester tester, WorkspaceKind kind) async {
    await tester.binding.setSurfaceSize(const Size(430, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    container = ProviderContainer.test(
      overrides: [activeWorkspaceKindProvider.overrideWithValue(kind)],
    );
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: TmsApp(assetLoader: catalog),
      ),
    );
    await tester.pump();
    await container.read(routerConfigProvider).replaceAll([
      NamedRoute(TmsRoute.approvals.name),
    ]);
    await tester.pumpAndSettle();
  }

  testWidgets('Family approvals leave out projects', (tester) async {
    await open(tester, WorkspaceKind.family);
    expect(find.text('Approve'), findsOneWidget);
    expect(find.text('All projects'), findsNothing);
    expect(find.textContaining(' · TK-'), findsNothing);

    // Back returns to More, from the button and from the system gesture.
    final router = container.read(routerConfigProvider);
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(router.topRoute.name, TmsRoute.more.name);
    TmsRoute.approvals.open(tester.element(find.byType(Scaffold).first));
    await tester.pumpAndSettle();
    expect(router.topRoute.name, TmsRoute.approvals.name);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(router.topRoute.name, TmsRoute.more.name);
  });

  testWidgets('Business approvals filter and label by project', (tester) async {
    await open(tester, WorkspaceKind.business);
    expect(find.text('All projects'), findsOneWidget);
    expect(find.textContaining(' · TK-'), findsOneWidget);
  });
}
