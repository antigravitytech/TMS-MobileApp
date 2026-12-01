import '../../support/english_catalog.dart';
import 'package:auto_route/auto_route.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sabi_pipu_tms/app/tms_app.dart';
import 'package:sabi_pipu_tms/router/router_config.dart';
import 'package:sabi_pipu_tms/router/tms_routes.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late EnglishCatalog catalog;
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await EasyLocalization.ensureInitialized();
    catalog = await EnglishCatalog.preload();
  });
  testWidgets(
    'Business calendar and guest invitation open through their routes',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      await EasyLocalization.ensureInitialized();
      final container = ProviderContainer();
      addTearDown(container.dispose);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: TmsApp(assetLoader: catalog),
        ),
      );
      await tester.pump();
      final router = container.read(routerConfigProvider);
      await router.replaceAll([NamedRoute(TmsRoute.calendar.name)]);
      await tester.pumpAndSettle();
      expect(find.text('calendar.title'.tr()), findsWidgets);
      await tester.tap(find.byTooltip('calendar.new'.tr()));
      await tester.pumpAndSettle();
      await tester.tap(find.text('calendar.book.title'.tr()).last);
      await tester.pumpAndSettle();
      expect(find.text('calendar.book.who'.tr()), findsWidgets);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await router.replaceAll([NamedRoute(TmsRoute.visitors.name)]);
      await tester.pumpAndSettle();
      await tester.tap(find.text('visitors.invite_a_guest'.tr()).last);
      await tester.pumpAndSettle();
      expect(find.text('visitors.guests_name'.tr()), findsWidgets);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 5));
    },
  );
}
