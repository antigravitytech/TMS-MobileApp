import 'package:auto_route/auto_route.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sabi_pipu_tms/app/tms_app.dart';
import 'package:sabi_pipu_tms/modules/admin/application/admin_controller.dart';
import 'package:sabi_pipu_tms/modules/attendance/application/attendance_controller.dart';
import 'package:sabi_pipu_tms/modules/attendance/domain/attendance.dart';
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

  Future<void> open(WidgetTester tester, WorkspaceKind kind) async {
    await tester.binding.setSurfaceSize(const Size(430, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final container = ProviderContainer.test(
      overrides: [
        activeWorkspaceKindProvider.overrideWithValue(kind),
        canManageWorkspaceProvider.overrideWithValue(false),
        attendanceBoardProvider.overrideWith(
          (ref) async => const [
            BoardEntry(name: 'Benjamin Franklin', status: DayStatus.absent),
          ],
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
      NamedRoute(TmsRoute.attendance.name),
    ]);
    await tester.pump(const Duration(seconds: 1));
  }

  testWidgets('Family attendance is Check-in with a Family tab', (
    tester,
  ) async {
    await open(tester, WorkspaceKind.family);
    expect(find.text('Check-in'), findsOneWidget);
    expect(find.text('Attendance'), findsNothing);
    expect(find.text('Team'), findsNothing);
    await tester.tap(find.text('Family'));
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    expect(find.text('FAMILY · 0 OF 1 IN'), findsOneWidget);
    expect(find.text('Benjamin Franklin'), findsOneWidget);
  });

  testWidgets('Business keeps Attendance and Team', (tester) async {
    await open(tester, WorkspaceKind.business);
    expect(find.text('Attendance'), findsOneWidget);
    await tester.tap(find.text('Team'));
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    expect(find.text('TEAM · 0 OF 1 IN'), findsOneWidget);
  });
}
