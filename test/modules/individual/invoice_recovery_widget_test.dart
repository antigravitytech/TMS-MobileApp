import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sabi_pipu_tms/modules/individual/presentation/widgets/new_invoice_sheet.dart';
import 'package:sabi_pipu_tms/theme/tms_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/english_catalog.dart';
import 'support/invoice_fixture.dart';

void main() {
  testWidgets(
    'New invoice resumes a pending document after the sheet is reopened',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      late EnglishCatalog catalog;
      await tester.runAsync(() async {
        SharedPreferences.setMockInitialValues({});
        FlutterSecureStorage.setMockInitialValues({});
        await EasyLocalization.ensureInitialized();
        catalog = await EnglishCatalog.preload();
      });
      final transport = InvoiceTransport()..failDocumentSave = true;
      final container = invoiceContainer(transport);
      final navigator = GlobalKey<NavigatorState>();
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: EasyLocalization(
            supportedLocales: const [Locale('en')],
            fallbackLocale: const Locale('en'),
            path: 'assets/translations',
            saveLocale: false,
            assetLoader: catalog,
            child: Builder(
              builder: (context) => MaterialApp(
                navigatorKey: navigator,
                theme: TmsTheme.dark,
                locale: context.locale,
                supportedLocales: context.supportedLocales,
                localizationsDelegates: context.localizationDelegates,
                home: Scaffold(
                  body: Builder(
                    builder: (context) => TextButton(
                      onPressed: () => showNewInvoiceSheet(context, 'ws'),
                      child: const Text('Open invoice form'),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );

      Future<void> openSheet() async {
        await tester.tap(find.text('Open invoice form'));
        await tester.pumpAndSettle();
      }

      await tester.pumpAndSettle();
      await openSheet();
      await tester.enterText(find.byType(TextField), '97500');
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();
      await tester.tap(find.text('Create invoice'));
      await tester.pumpAndSettle();
      expect(find.text('Retry document save'), findsOneWidget);
      expect(find.textContaining('INV-205 was created'), findsOneWidget);

      navigator.currentState!.pop();
      await tester.pumpAndSettle();
      await openSheet();
      expect(find.text('Create another invoice'), findsOneWidget);
      transport.failDocumentSave = false;
      await tester.tap(find.text('Retry document save'));
      await tester.pumpAndSettle();

      expect(find.text('Invoice document saved.'), findsOneWidget);
      expect(find.text('Retry document save'), findsNothing);
      expect(transport.writes.map((request) => request.$1), [
        '/home/space-action/ws/',
        '/home/save-invoice/ws/i2/',
        '/home/save-invoice/ws/i2/',
      ]);
    },
  );
}
