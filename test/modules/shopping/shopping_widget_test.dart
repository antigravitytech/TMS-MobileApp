import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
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
    'adds an item with a note from the sheet and removes it after confirming',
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

      // Local saves run on real async I/O, and busy spinners never settle, so
      // pump in short real-time steps until the write lands.
      Future<void> finishLocalWrite() async {
        for (var i = 0; i < 30; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 20)),
          );
          await tester.pump(const Duration(milliseconds: 100));
        }
      }

      Finder sheetField(int index) => find
          .descendant(
            of: find.byType(BottomSheet),
            matching: find.byType(TextField),
          )
          .at(index);

      await tester.tap(find.byTooltip('Add item'));
      await tester.pumpAndSettle();
      await tester.enterText(sheetField(0), 'Plantain');
      await tester.enterText(sheetField(1), 'Ripe ones');
      await tester.tap(find.text('Save'));
      await finishLocalWrite();
      expect(find.byType(BottomSheet), findsNothing);
      expect(
        container
            .read(localWorkspacesProvider)
            .requireValue
            .active!
            .items(WorkspaceSection.shopping)
            .map((row) => (row.title, row.notes)),
        contains(('Plantain', 'Ripe ones')),
      );
      expect(find.text('Ripe ones'), findsOneWidget);

      expect(find.text('Increase quantity by one'), findsNothing);

      Future<void> askToRemove() async {
        await tester.tap(find.byTooltip('Remove Plantain'));
        await tester.pumpAndSettle();
        expect(
          find.text('Remove “Plantain” from the shopping list?'),
          findsOneWidget,
        );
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
