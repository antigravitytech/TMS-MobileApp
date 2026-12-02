import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sabi_pipu_tms/core/network/network_calls_repository.dart';
import 'package:sabi_pipu_tms/modules/family/data/family_reference.dart';
import 'package:sabi_pipu_tms/modules/shopping/presentation/shopping_screen.dart';
import 'package:sabi_pipu_tms/modules/workspace/application/local_workspaces.dart';
import 'package:sabi_pipu_tms/modules/workspace/data/local_workspace_store.dart';
import 'package:sabi_pipu_tms/modules/workspace/domain/local_workspace.dart';
import 'package:sabi_pipu_tms/modules/workspace/domain/workspace_kind.dart';
import 'package:sabi_pipu_tms/theme/tms_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/english_catalog.dart';

void main() {
  testWidgets(
    'sets details, increases quantity and confirms removal in Shopping',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final family = familyReference();
      final container = ProviderContainer.test(
        overrides: [
          networkCallsRepositoryProvider.overrideWith(
            (_) => fail('Mock accessed network'),
          ),
        ],
      );
      late EnglishCatalog catalog;
      await tester.runAsync(() async {
        SharedPreferences.setMockInitialValues({});
        await LocalWorkspaceStore(
          await SharedPreferences.getInstance(),
        ).save(WorkspaceDirectory(activeId: family.id, workspaces: [family]));
        await container.read(localWorkspacesProvider.future);
        await EasyLocalization.ensureInitialized();
        catalog = await EnglishCatalog.preload();
      });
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
                theme: TmsTheme.dark,
                locale: context.locale,
                supportedLocales: context.supportedLocales,
                localizationsDelegates: context.localizationDelegates,
                home: ShoppingScreen(workspace: family),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      Finder field(String label) => find.byWidgetPredicate(
        (widget) =>
            widget is TextField && widget.decoration?.labelText == label,
      );

      await tester.enterText(find.byType(TextField), 'Plantain');
      await tester.tap(find.byTooltip('Quantity and category'));
      await tester.pumpAndSettle();
      await tester.enterText(field('Quantity'), '0');
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(
        find.text('Enter a whole number greater than zero.'),
        findsOneWidget,
      );

      await tester.enterText(field('Quantity'), '2');
      await tester.enterText(field('Category'), 'Produce');
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      Future<void> finishLocalWrite() async {
        await tester.pump();
        await tester.runAsync(container.pump);
        await tester.pumpAndSettle();
      }

      await tester.tap(find.text('Add'));
      await finishLocalWrite();
      expect(
        container
            .read(localWorkspacesProvider)
            .requireValue
            .active!
            .items(WorkspaceSection.shopping)
            .map((row) => row.title),
        contains('Plantain'),
      );
      expect(find.text('Qty 2 · Produce'), findsOneWidget);

      await tester.tap(find.byTooltip('Actions for Plantain'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Increase quantity by one'));
      await finishLocalWrite();
      expect(find.text('Qty 3 · Produce'), findsOneWidget);

      Future<void> askToRemove() async {
        await tester.tap(find.byTooltip('Actions for Plantain'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Remove item'));
        await tester.pumpAndSettle();
      }

      await askToRemove();
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(find.text('Plantain'), findsOneWidget);
      await askToRemove();
      await tester.tap(find.text('Remove'));
      await finishLocalWrite();
      expect(find.text('Plantain'), findsNothing);
      final saved = container
          .read(localWorkspacesProvider)
          .requireValue
          .active!;
      expect(
        saved.items(WorkspaceSection.shopping).map((row) => row.title),
        isNot(contains('Plantain')),
      );
    },
  );
}
