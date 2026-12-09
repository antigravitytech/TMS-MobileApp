import 'package:auto_route/auto_route.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sabi_pipu_tms/app/tms_app.dart';
import 'package:sabi_pipu_tms/router/router_config.dart';
import 'package:sabi_pipu_tms/router/tms_routes.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/english_catalog.dart';

/// The welcome screen fits its artwork, copy and both actions on common
/// phone heights, so people reach Get started without scrolling.
void main() {
  late EnglishCatalog catalog;
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await EasyLocalization.ensureInitialized();
    catalog = await EnglishCatalog.preload();
  });

  // Logical width, height, top inset and bottom inset.
  const phones = {
    'iPhone Pro Max': (440.0, 956.0, 62.0, 34.0),
    'iPhone 14': (390.0, 844.0, 47.0, 34.0),
    'iPhone 13 mini': (375.0, 812.0, 50.0, 34.0),
    'iPhone SE': (375.0, 667.0, 20.0, 0.0),
    'compact Android': (360.0, 740.0, 24.0, 24.0),
  };
  for (final MapEntry(key: name, value: (w, h, top, bottom))
      in phones.entries) {
    testWidgets('$name shows both welcome actions without scrolling', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 3;
      tester.view.physicalSize = Size(w * 3, h * 3);
      final insets = FakeViewPadding(top: top * 3, bottom: bottom * 3);
      tester.view.viewPadding = insets;
      tester.view.padding = insets;
      addTearDown(tester.view.reset);

      final container = ProviderContainer.test();
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: TmsApp(assetLoader: catalog),
        ),
      );
      await tester.pump();
      container.read(routerConfigProvider).replaceAll([
        NamedRoute(TmsRoute.welcome.name),
      ]).ignore();
      for (var i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 200));
      }

      final account = find.text('I already have an account');
      expect(find.text('Get started'), findsOneWidget);
      expect(account, findsOneWidget);
      final scroll = tester.state<ScrollableState>(
        find.byType(Scrollable).first,
      );
      expect(scroll.position.maxScrollExtent, 0);
      expect(tester.getRect(account).bottom, lessThanOrEqualTo(h - bottom));
    });
  }
}
