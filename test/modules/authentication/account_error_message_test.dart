import 'package:easy_localization/easy_localization.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sabi_pipu_tms/core/network/api_response.dart';
import 'package:sabi_pipu_tms/modules/authentication/domain/account.dart';
import 'package:sabi_pipu_tms/modules/authentication/presentation/widgets/account_action_form.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/english_catalog.dart';

void main() {
  late EnglishCatalog catalog;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    await EasyLocalization.ensureInitialized();
    catalog = await EnglishCatalog.preload();
  });

  Future<List<String>> messages(
    WidgetTester tester,
    List<AccountFailure> failures,
  ) async {
    late List<String> result;
    await tester.pumpWidget(
      EasyLocalization(
        supportedLocales: const [Locale('en')],
        path: 'assets/translations',
        assetLoader: catalog,
        child: Builder(
          builder: (context) => MaterialApp(
            locale: context.locale,
            localizationsDelegates: context.localizationDelegates,
            supportedLocales: context.supportedLocales,
            home: Builder(
              builder: (context) {
                result = [
                  for (final f in failures) accountErrorMessage(context, f),
                ];
                return const SizedBox();
              },
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return result;
  }

  testWidgets('the server detail comes first, then the status', (tester) async {
    expect(
      await messages(tester, const [
        // A refused sign-in, as the backend answers it.
        AccountFailure(
          NetworkFailureType.unauthorized,
          code: AccountFailure.invalidCredentials,
          detail: 'Invalid email or password.',
        ),
        // The same refusal without a detail.
        AccountFailure(
          NetworkFailureType.unauthorized,
          code: AccountFailure.invalidCredentials,
        ),
        // A blank detail is no detail.
        AccountFailure(NetworkFailureType.unauthorized, detail: '  '),
      ]),
      [
        'Invalid email or password.',
        'That email and password don’t match. Check them and try again.',
        'Your session has expired. Please sign in again.',
      ],
    );
  });
}
