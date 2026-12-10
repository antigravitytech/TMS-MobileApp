import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sabi_pipu_tms/modules/authentication/domain/account.dart';
import 'package:sabi_pipu_tms/modules/authentication/presentation/awaiting_approval_screen.dart';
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

  AccountWorkspace workspace(String approval, {String? reason}) =>
      AccountWorkspace.fromJson({
        'id': 'w1',
        'name': 'Fixture Studio',
        'kind': 'individual',
        'approval_status': approval,
        'rejected_reason': reason,
      });

  Future<void> pump(WidgetTester tester, List<AccountWorkspace> list) async {
    await tester.pumpWidget(
      EasyLocalization(
        supportedLocales: const [Locale('en')],
        path: 'assets/translations',
        fallbackLocale: const Locale('en'),
        assetLoader: catalog,
        child: Builder(
          builder: (context) => ProviderScope(
            child: MaterialApp(
              locale: context.locale,
              supportedLocales: context.supportedLocales,
              localizationsDelegates: context.localizationDelegates,
              home: AwaitingApprovalScreen(workspaces: list),
            ),
          ),
        ),
      ),
    );
    // The ripple repeats, so pump past the entrance instead of settling.
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  testWidgets('a pending workspace waits with only Sign out', (tester) async {
    await pump(tester, [workspace('pending')]);
    expect(find.text('Waiting for approval'), findsOneWidget);
    expect(find.textContaining('Fixture Studio'), findsOneWidget);
    expect(find.text('Under review', skipOffstage: false), findsOneWidget);
    expect(find.widgetWithText(OutlinedButton, 'Sign out'), findsOneWidget);
    expect(find.byType(FilledButton), findsNothing);
  });

  testWidgets('a declined workspace shows the reason', (tester) async {
    await pump(tester, [workspace('rejected', reason: 'Fixture reason')]);
    expect(find.text('Workspace not approved'), findsOneWidget);
    expect(find.text('Fixture reason'), findsOneWidget);
    expect(find.text('Not approved', skipOffstage: false), findsOneWidget);
  });
}
