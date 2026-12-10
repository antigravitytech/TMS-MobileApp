import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sabi_pipu_tms/modules/journal/application/journal_controller.dart';
import 'package:sabi_pipu_tms/modules/journal/data/journal_repository.dart';
import 'package:sabi_pipu_tms/modules/journal/presentation/journal_screen.dart';
import 'package:sabi_pipu_tms/shared/design/tms_icons.dart';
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
    'composer stays compact, keeps the selected color and saves a reminder',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 844);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetViewInsets);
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
      await tester.tap(find.byTooltip('New note'));
      await tester.pumpAndSettle();

      Finder sheet(Color color) => find.ancestor(
        of: find.byType(TextField).first,
        matching: find.byWidgetPredicate(
          (widget) => widget is Material && widget.color == color,
        ),
      );
      expect(
        tester.getRect(sheet(const Color(0xff36354e))).top,
        greaterThan(400),
      );
      final fifthSwatch = find.byTooltip('Note colour 5');
      await tester.tap(fifthSwatch);
      await tester.pumpAndSettle();
      final selected = sheet(const Color(0xff453e3a));
      expect(selected, findsOneWidget);
      expect(
        find.descendant(of: fifthSwatch, matching: find.byIcon(TmsIcons.check)),
        findsOneWidget,
      );

      await tester.enterText(find.byType(TextField).first, 'A new plan');
      await tester.enterText(find.byType(TextField).last, 'Book the room');
      tester.view.viewInsets = const FakeViewPadding(bottom: 420);
      await tester.pumpAndSettle();
      expect(tester.getRect(selected).bottom, closeTo(424, 1));
      expect(tester.takeException(), isNull);
      tester.view.resetViewInsets();
      await tester.pumpAndSettle();

      final alarm = find.byTooltip('Remind me');
      expect(
        find.descendant(of: alarm, matching: find.byIcon(TmsIcons.alarm)),
        findsOneWidget,
      );
      final save = find.text('Save note');
      expect(
        tester.getCenter(alarm).dx,
        greaterThan(tester.getCenter(save).dx),
      );
      expect(tester.getCenter(alarm).dy, closeTo(tester.getCenter(save).dy, 1));
      await tester.tap(alarm);
      await tester.pumpAndSettle();
      final dialog = find.byType(DatePickerDialog);
      final ok = MaterialLocalizations.of(tester.element(dialog)).okButtonLabel;
      await tester.tap(find.text(ok));
      await tester.pumpAndSettle();
      expect(find.byType(TimePickerDialog), findsOneWidget);
      await tester.tap(find.text(ok));
      await tester.pumpAndSettle();
      final chip = find.byTooltip('Clear reminder');
      expect(chip, findsOneWidget);
      expect(
        tester.getCenter(chip).dy,
        lessThan(tester.getCenter(find.byTooltip('Note colour 1')).dy),
      );
      await tester.tap(save);
      await tester.pumpAndSettle();

      final note = container
          .read(journalProvider)
          .requireValue
          .singleWhere((note) => note.title == 'A new plan');
      expect(note.color, 'amber');
      expect(note.body, 'Book the room');
      expect(note.remindAt, isNotNull);
    },
  );

  testWidgets('pin reflects its state and tapping a note edits it', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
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
    expect(find.byIcon(TmsIcons.pinned), findsOneWidget);
    await tester.tap(find.byTooltip('Unpin'));
    await tester.pumpAndSettle();
    expect(find.byIcon(TmsIcons.pinned), findsNothing);
    expect(find.byTooltip('Unpin'), findsNothing);

    await tester.tap(find.text('Portal review'));
    await tester.pumpAndSettle();
    final title = find.widgetWithText(TextField, 'Portal review');
    expect(title, findsOneWidget);
    await tester.enterText(title, 'Portal review v2');
    await tester.tap(find.text('Save note'));
    await tester.pumpAndSettle();
    expect(find.text('Portal review v2'), findsOneWidget);
    expect(
      container
          .read(journalProvider)
          .requireValue
          .where((n) => n.title.startsWith('Portal review')),
      hasLength(1),
    );
  });
}
