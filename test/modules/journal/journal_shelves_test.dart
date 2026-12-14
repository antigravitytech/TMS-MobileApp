import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sabi_pipu_tms/modules/journal/data/journal_repository.dart';
import 'package:sabi_pipu_tms/modules/journal/presentation/journal_screen.dart';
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

  testWidgets('notes move to the archive and trash, and back', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 1400);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final container = ProviderContainer.test(
      overrides: [
        journalRepositoryProvider.overrideWithValue(MockJournalRepository()),
      ],
    );
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: EasyLocalization(
          supportedLocales: const [Locale('en')],
          path: 'assets/translations',
          assetLoader: catalog,
          child: Builder(
            builder: (context) => MaterialApp(
              locale: context.locale,
              localizationsDelegates: context.localizationDelegates,
              supportedLocales: context.supportedLocales,
              home: const JournalScreen(),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    Future<void> menu(String note, String action) async {
      await tester.longPress(find.text(note));
      await tester.pumpAndSettle();
      await tester.tap(find.text(action).last);
      await tester.pumpAndSettle();
    }

    Future<void> tab(String label) async {
      await tester.ensureVisible(find.text(label).first);
      await tester.pumpAndSettle();
      await tester.tap(find.text(label).first);
      await tester.pumpAndSettle();
    }

    await menu('Portal review', 'Archive');
    expect(find.text('Filed in the archive'), findsOneWidget);
    expect(find.text('Portal review'), findsNothing);
    await menu('Sprint 14 retro', 'Move to trash');
    expect(find.text('Sprint 14 retro'), findsNothing);

    await tab('Archive');
    expect(find.text('Portal review'), findsOneWidget);
    await menu('Portal review', 'Move back to notes');
    expect(find.text('Portal review'), findsNothing);

    await tab('Trash');
    expect(find.text('Sprint 14 retro'), findsOneWidget);
    await tester.tap(find.text('Empty trash'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Empty trash').last);
    await tester.pumpAndSettle();
    expect(find.text('Sprint 14 retro'), findsNothing);

    await tab('All notes');
    expect(find.text('Portal review'), findsOneWidget);
    expect(find.text('Sprint 14 retro'), findsNothing);

    // Search asks the repository for matching notes.
    await tester.tap(find.byTooltip('Search notes'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'cake');
    await tester.pumpAndSettle();
    expect(find.text('Tunde’s birthday'), findsOneWidget);
    expect(find.text('Portal review'), findsNothing);
  });
}
