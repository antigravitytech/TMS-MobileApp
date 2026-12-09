import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sabi_pipu_tms/shared/animation/slide_up_entrance.dart';

void main() {
  test('staggered wraps each widget in order and leaves spacers', () {
    final children = SlideUpEntrance.staggered([
      const Text('A'),
      const SizedBox(height: 8),
      const Text('B'),
      const Text('C'),
    ], from: 2);
    expect(children[1], isA<SizedBox>());
    final entrances = children.whereType<SlideUpEntrance>().toList();
    expect(entrances, hasLength(3));
    // Each starts a step after the one before and settles in the same time.
    expect(entrances[1].start, greaterThan(entrances[0].start));
    expect(entrances[2].start, greaterThan(entrances[1].start));
    expect(
      entrances[0].end - entrances[0].start,
      closeTo(entrances[1].end - entrances[1].start, 1e-9),
    );
    expect(entrances.last.end, lessThanOrEqualTo(1));
  });

  testWidgets('a widget slides up 22px into place and stays visible', (
    tester,
  ) async {
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(),
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: SlideUpEntrance.ordered(order: 0, child: const Text('Hi')),
        ),
      ),
    );
    Offset offset() {
      final m = tester
          .widget<Transform>(
            find.ancestor(
              of: find.text('Hi'),
              matching: find.byType(Transform),
            ),
          )
          .transform
          .getTranslation();
      return Offset(m.x, m.y);
    }

    expect(offset(), const Offset(0, 22));
    expect(find.byType(Opacity), findsNothing);
    await tester.pump(const Duration(milliseconds: 1350));
    expect(offset(), Offset.zero);
  });
}
