import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sabi_pipu_tms/shared/widgets/tms_option_sheet.dart';

void main() {
  testWidgets('the sheet ticks the current choice and returns the pick', (
    tester,
  ) async {
    String? picked;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () async => picked = await showTmsOptionSheet<String>(
                context,
                title: 'Order',
                selected: 'old',
                options: const [
                  (value: 'old', label: 'Oldest first'),
                  (value: 'new', label: 'Newest first'),
                ],
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.text('Order'), findsOneWidget);
    expect(
      find.ancestor(
        of: find.text('Oldest first'),
        matching: find.byWidgetPredicate(
          (w) => w is Semantics && w.properties.selected == true,
        ),
      ),
      findsOneWidget,
    );
    await tester.tap(find.text('Newest first'));
    await tester.pumpAndSettle();
    expect(picked, 'new');
    expect(find.text('Order'), findsNothing);
  });
}
