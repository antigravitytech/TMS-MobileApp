import 'package:flutter_test/flutter_test.dart';
import 'package:sabi_pipu_tms/modules/visitors/domain/visit_pass.dart';

void main() {
  test('the next visit slot is the next half hour, rolling over midnight', () {
    expect(
      nextVisitSlot(DateTime(2026, 12, 8, 14, 10)),
      DateTime(2026, 12, 8, 14, 30),
    );
    expect(
      nextVisitSlot(DateTime(2026, 12, 8, 14, 30)),
      DateTime(2026, 12, 8, 15),
    );
    expect(nextVisitSlot(DateTime(2026, 12, 8, 23, 45)), DateTime(2026, 12, 9));
  });
}
