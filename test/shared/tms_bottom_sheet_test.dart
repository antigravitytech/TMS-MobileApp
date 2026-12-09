import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sabi_pipu_tms/shared/widgets/tms_bottom_sheet.dart';
import 'package:sabi_pipu_tms/theme/tms_theme.dart';

void main() {
  Future<void> open(
    WidgetTester tester, {
    required bool expand,
    required Widget body,
  }) async {
    tester.view
      ..physicalSize = const Size(400, 800)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: TmsTheme.dark,
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () => showTmsBottomSheet<void>(
                  context: context,
                  expand: expand,
                  showDragHandle: expand,
                  builder: (_) => body,
                ),
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
  }

  testWidgets('tall content is capped at 90% of the screen and scrolls', (
    tester,
  ) async {
    await open(
      tester,
      expand: false,
      body: ListView(
        shrinkWrap: true,
        children: [for (var i = 0; i < 100; i++) Text('Row $i')],
      ),
    );
    final sheet = tester.getRect(find.byType(BottomSheet));
    expect(sheet.height, lessThanOrEqualTo(800 * .9));
    expect(sheet.top, greaterThanOrEqualTo(800 * .1));
    expect(tester.takeException(), isNull);
  });

  testWidgets('expand fills the capped height without overflowing', (
    tester,
  ) async {
    await open(
      tester,
      expand: true,
      body: const Column(
        children: [
          Expanded(child: Placeholder()),
          Text('Composer'),
        ],
      ),
    );
    final sheet = tester.getRect(find.byType(BottomSheet));
    expect(sheet.height, closeTo(800 * .9, 1));
    expect(find.text('Composer'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
