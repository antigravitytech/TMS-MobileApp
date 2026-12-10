import 'package:auto_route/auto_route.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sabi_pipu_tms/app/tms_app.dart';
import 'package:sabi_pipu_tms/core/config/environment.dart';
import 'package:sabi_pipu_tms/modules/authentication/presentation/sign_in_screen.dart';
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

  testWidgets('forgot password sends a link, then resets with the code', (
    tester,
  ) async {
    final container = ProviderContainer.test(
      overrides: [
        environmentProvider.overrideWithValue(
          const AppEnvironment(source: DataSource.mock),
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
    final router = container.read(routerConfigProvider);
    await router.replaceAll([NamedRoute(TmsRoute.signIn.name)]);
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).first, 'ada@example.test');
    final forgot = find.text('Forgot password?');
    await tester.ensureVisible(forgot);
    await tester.tap(forgot);
    await tester.pumpAndSettle();

    expect(find.text('Forgot your password?'), findsOneWidget);
    // Carries over the email typed on sign-in.
    expect(find.text('ada@example.test'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'not-an-email');
    await tester.tap(find.text('Send reset link'));
    await tester.pumpAndSettle();
    expect(find.text('Enter a valid email address.'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'ada@example.test');
    await tester.tap(find.text('Send reset link'));
    await tester.pumpAndSettle();
    expect(find.text('Check your email'), findsOneWidget);
    expect(find.textContaining('ada@example.test'), findsOneWidget);

    await tester.tap(find.text('Enter reset code'));
    await tester.pumpAndSettle();
    expect(find.text('Set a new password'), findsOneWidget);
    final fields = find.byType(TextField);
    expect(fields, findsNWidgets(3));

    final save = find.widgetWithText(FilledButton, 'Reset password');
    await tester.enterText(fields.at(0), 'fixture-code');
    await tester.enterText(fields.at(1), 'short');
    await tester.ensureVisible(save);
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(find.text('Use 8 to 128 characters.'), findsOneWidget);

    await tester.enterText(fields.at(1), 'fixture-password');
    await tester.enterText(fields.at(2), 'different-password');
    await tester.ensureVisible(save);
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(find.text("The passwords don't match."), findsOneWidget);

    await tester.enterText(fields.at(2), 'fixture-password');
    await tester.ensureVisible(save);
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(find.byType(SignInScreen), findsOneWidget);
    expect(
      find.text('Password reset. Sign in with your new password.'),
      findsOneWidget,
    );
  });
}
