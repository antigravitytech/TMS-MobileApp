import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sabi_pipu_tms/shared/design/design_widgets.dart';

void main() {
  Future<void> show(WidgetTester tester, Widget child, {bool reduce = false}) =>
      tester.pumpWidget(
        MediaQuery(
          data: MediaQueryData(disableAnimations: reduce),
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: Center(child: child),
          ),
        ),
      );

  double opacity(WidgetTester tester) => tester
      .widget<Opacity>(
        find.ancestor(of: find.text('Hi'), matching: find.byType(Opacity)),
      )
      .opacity;

  Offset offset(WidgetTester tester) => tester
      .widget<Transform>(
        find.ancestor(of: find.text('Hi'), matching: find.byType(Transform)),
      )
      .transform
      .getTranslation()
      .let((v) => Offset(v.x, v.y));

  testWidgets('rise waits its stagger, then rises 14px over 550ms', (
    tester,
  ) async {
    await show(tester, const DesignRise(order: 2, child: Text('Hi')));
    expect(opacity(tester), 0);
    expect(offset(tester), const Offset(0, 14));
    // Still waiting out the 120ms stagger.
    await tester.pump(const Duration(milliseconds: 100));
    expect(opacity(tester), 0);
    await tester.pump(const Duration(milliseconds: 20));
    await tester.pump(const Duration(milliseconds: 550));
    expect(opacity(tester), 1);
    expect(offset(tester), Offset.zero);
  });

  testWidgets('slide left starts 30px to the right', (tester) async {
    await show(
      tester,
      const DesignRise(style: DesignRiseStyle.slideLeft, child: Text('Hi')),
    );
    expect(offset(tester), const Offset(30, 0));
    await tester.pump(const Duration(milliseconds: 450));
    expect(offset(tester), Offset.zero);
  });

  testWidgets('reduced motion shows it at once', (tester) async {
    await show(
      tester,
      const DesignRise(order: 3, child: Text('Hi')),
      reduce: true,
    );
    expect(opacity(tester), 1);
    expect(offset(tester), Offset.zero);
  });
}

extension<T> on T {
  R let<R>(R Function(T) f) => f(this);
}
