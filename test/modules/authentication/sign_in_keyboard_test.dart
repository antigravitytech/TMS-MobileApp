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

/// An iPhone screen in points: its size, the notch or status bar, the home
/// bar, and the keyboard height with the Passwords bar above it.
typedef _Phone = ({
  double width,
  double height,
  double top,
  double bottom,
  double keyboard,
});

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late EnglishCatalog catalog;

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await EasyLocalization.ensureInitialized();
    catalog = await EnglishCatalog.preload();
  });

  void showScreen(WidgetTester tester, _Phone phone, {double keyboard = 0}) {
    const ratio = 3.0;
    tester.view.devicePixelRatio = ratio;
    tester.view.physicalSize = Size(phone.width, phone.height) * ratio;
    tester.view.viewPadding = FakeViewPadding(
      top: phone.top * ratio,
      bottom: phone.bottom * ratio,
    );
    // iOS reports the keyboard as a bottom inset, and the home bar's
    // padding drops to zero while it is up.
    tester.view.padding = FakeViewPadding(
      top: phone.top * ratio,
      bottom: keyboard > 0 ? 0 : phone.bottom * ratio,
    );
    tester.view.viewInsets = FakeViewPadding(bottom: keyboard * ratio);
  }

  Future<void> openSignIn(WidgetTester tester, _Phone phone) async {
    showScreen(tester, phone);
    addTearDown(tester.view.reset);
    final container = ProviderContainer.test();
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: TmsApp(assetLoader: catalog),
      ),
    );
    await tester.pump();
    await container.read(routerConfigProvider).replaceAll([
      NamedRoute(TmsRoute.signIn.name),
    ]);
    await tester.pumpAndSettle();
  }

  bool focused(WidgetTester tester, Finder field) => tester
      .widget<EditableText>(
        find.descendant(of: field, matching: find.byType(EditableText)),
      )
      .focusNode
      .hasFocus;

  // Opening the keyboard leaves these screens under the compact layout's
  // 440-point threshold, which used to rebuild the form and close the
  // keyboard again as soon as a field was tapped.
  const phones = <String, _Phone>{
    'iPhone X, XS, 11 Pro, 12 mini and 13 mini': (
      width: 375,
      height: 812,
      top: 50,
      bottom: 34,
      keyboard: 336,
    ),
    'iPhone SE': (width: 375, height: 667, top: 20, bottom: 0, keyboard: 260),
    'iPhone 14': (width: 390, height: 844, top: 47, bottom: 34, keyboard: 336),
  };

  for (final MapEntry(key: name, value: phone) in phones.entries) {
    testWidgets('the keyboard stays open on an $name', (tester) async {
      await openSignIn(tester, phone);
      final email = find.byType(TextField).first;
      final password = find.byType(TextField).last;

      for (final field in [email, password]) {
        await tester.tap(field);
        await tester.pump();
        showScreen(tester, phone, keyboard: phone.keyboard);
        await tester.pumpAndSettle();

        expect(focused(tester, field), isTrue);
        expect(find.text('Welcome back'), findsOneWidget);
        await tester.enterText(field, 'typed');
        expect(tester.widget<TextField>(field).controller?.text, 'typed');

        showScreen(tester, phone);
        await tester.pumpAndSettle();
      }
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('a field keeps its focus when the phone turns sideways', (
    tester,
  ) async {
    const portrait = (
      width: 375.0,
      height: 812.0,
      top: 50.0,
      bottom: 34.0,
      keyboard: 336.0,
    );
    await openSignIn(tester, portrait);
    final email = find.byType(TextField).first;
    await tester.tap(email);
    await tester.pumpAndSettle();
    expect(focused(tester, email), isTrue);

    // Sideways the screen is short enough for the compact layout, which
    // moves the header into the list above the form.
    showScreen(tester, (
      width: 812,
      height: 375,
      top: 0,
      bottom: 21,
      keyboard: 0,
    ));
    await tester.pumpAndSettle();
    expect(focused(tester, email), isTrue);
    expect(tester.takeException(), isNull);
  });
}
