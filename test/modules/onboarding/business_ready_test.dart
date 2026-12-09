import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sabi_pipu_tms/core/config/environment.dart';
import 'package:sabi_pipu_tms/modules/authentication/application/account_session.dart';
import 'package:sabi_pipu_tms/modules/authentication/domain/account.dart';
import 'package:sabi_pipu_tms/modules/onboarding/presentation/business_ready_screen.dart';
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

  Future<void> show(WidgetTester tester, String approval) async {
    final container = ProviderContainer(
      overrides: [
        environmentProvider.overrideWithValue(
          const AppEnvironment(source: DataSource.live),
        ),
        accountWorkspacesProvider.overrideWith(
          (_) async => [
            AccountWorkspace.fromJson({
              'id': 'w',
              'name': 'JediCare',
              'kind': 'business',
              'approval_status': approval,
            }),
          ],
        ),
      ],
    );
    addTearDown(container.dispose);
    container
        .read(accountSessionProvider.notifier)
        .update(
          const Account(
            id: 'me',
            email: 'elon@example.test',
            firstName: 'Elon',
            lastName: 'Musk',
            verified: true,
          ),
        );
    await tester.pumpWidget(
      EasyLocalization(
        supportedLocales: const [Locale('en')],
        path: 'assets/translations',
        assetLoader: catalog,
        startLocale: const Locale('en'),
        child: UncontrolledProviderScope(
          container: container,
          child: Builder(
            builder: (context) => MaterialApp(
              locale: context.locale,
              supportedLocales: context.supportedLocales,
              localizationsDelegates: context.localizationDelegates,
              home: const MediaQuery(
                data: MediaQueryData(disableAnimations: true),
                child: BusinessReadyScreen(),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  FilledButton goToMyDay(WidgetTester tester) => tester.widget<FilledButton>(
    find.widgetWithText(FilledButton, 'Go to my day'),
  );

  testWidgets('while awaiting approval it waits here, with sign out', (
    tester,
  ) async {
    await show(tester, 'pending');
    expect(find.text("You're all set, Elon"), findsOneWidget);
    expect(
      find.textContaining('JediCare is awaiting approval'),
      findsOneWidget,
    );
    expect(goToMyDay(tester).onPressed, isNull);
    expect(find.text('Sign out'), findsOneWidget);
    // A new account has nothing waiting, so no summary.
    expect(find.textContaining('due today'), findsNothing);
  });

  testWidgets('once approved, the dashboard can open', (tester) async {
    await show(tester, 'approved');
    expect(find.textContaining('awaiting approval'), findsNothing);
    expect(goToMyDay(tester).onPressed, isNotNull);
  });
}
