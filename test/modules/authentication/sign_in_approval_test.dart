import 'package:auto_route/auto_route.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sabi_pipu_tms/app/tms_app.dart';
import 'package:sabi_pipu_tms/core/config/environment.dart';
import 'package:sabi_pipu_tms/core/network/api_response.dart';
import 'package:sabi_pipu_tms/modules/authentication/application/account_session.dart';
import 'package:sabi_pipu_tms/modules/authentication/application/sign_in_notifier.dart';
import 'package:sabi_pipu_tms/modules/authentication/data/auth_repository.dart';
import 'package:sabi_pipu_tms/modules/authentication/domain/account.dart';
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

  testWidgets(
    'a sign-in waiting for approval opens the waiting page and retries',
    (tester) async {
      final repository = _ApprovalFixture();
      final container = ProviderContainer.test(
        overrides: [
          environmentProvider.overrideWithValue(
            const AppEnvironment(source: DataSource.live),
          ),
          authRepositoryProvider.overrideWithValue(repository),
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
        NamedRoute(TmsRoute.signIn.name),
      ]);
      await tester.pumpAndSettle();
      // Keep the sign-in notifier alive across the test's direct calls.
      final keep = container.listen(signInProvider, (_, _) {});
      addTearDown(keep.close);

      await tester.enterText(find.byType(TextField).first, 'ada@example.test');
      await tester.enterText(find.byType(TextField).last, 'fixture-password');
      final submit = find.widgetWithText(FilledButton, 'Sign in');
      await tester.ensureVisible(submit);
      await tester.tap(submit);
      for (var i = 0; i < 12; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }

      // No toast: the waiting page, with the server's message.
      expect(find.text('Waiting for approval'), findsOneWidget);
      expect(
        find.text('Fixture Studio is waiting for approval.'),
        findsOneWidget,
      );
      expect(find.widgetWithText(OutlinedButton, 'Sign out'), findsOneWidget);
      expect(container.read(accountSessionProvider), isNull);

      // Approved: the held sign-in goes through as a normal sign-in.
      repository.approved = true;
      await container.read(signInProvider.notifier).checkApproval();
      expect(container.read(signInProvider), SignInStatus.signedIn);
      expect(container.read(accountSessionProvider)?.email, 'ada@example.test');
      expect(repository.attempts, 2);
    },
  );
}

class _ApprovalFixture implements AuthRepository {
  int attempts = 0;
  bool approved = false;

  @override
  ({String email, String password}) get initialCredentials =>
      (email: '', password: '');

  @override
  Future<Account> signIn(
    String email,
    String password,
    bool remember,
    Duration delay,
  ) async {
    attempts++;
    if (!approved) {
      throw const AccountFailure(
        NetworkFailureType.forbidden,
        code: 'workspace_pending_approval',
        detail: 'Fixture Studio is waiting for approval.',
      );
    }
    return Account(
      id: 'fixture-approval-account',
      email: email,
      firstName: 'Ada',
      lastName: 'Obi',
      verified: true,
    );
  }

  @override
  Future<Account?> restore() async => null;

  @override
  Future<void> signOut() async {}
}
