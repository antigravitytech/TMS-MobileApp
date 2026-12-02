import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sabi_pipu_tms/core/network/network_calls_repository.dart';
import 'package:sabi_pipu_tms/modules/visitors/application/visitors_controller.dart';
import 'package:sabi_pipu_tms/modules/visitors/domain/visit_pass.dart';

void main() {
  test('the mock front desk sees every guest and moves them along', () async {
    final c = ProviderContainer.test(
      overrides: [
        networkCallsRepositoryProvider.overrideWith(
          (_) => fail('Mock contacted network'),
        ),
      ],
    );
    final sub = c.listen(frontDeskProvider, (_, _) {});
    addTearDown(sub.close);
    final passes = await c.read(frontDeskProvider.future);
    expect(passes.every((p) => p.canDesk), isTrue);
    expect(passes.map((p) => p.status), containsAll(['expected', 'inside']));

    final desk = c.read(frontDeskProvider.notifier);
    final john = await desk.find('finj54e');
    expect(john.guest, 'John Okafor');
    final arrived = await desk.act(john, PassAction.arrive);
    expect(arrived.status, 'waiting');
    expect(arrived.arrivedAt, isNotNull);
    await desk.act(arrived, PassAction.inside);
    final inside = c
        .read(frontDeskProvider)
        .value!
        .firstWhere((p) => p.id == john.id);
    expect(inside.status, 'inside');

    final now = DateTime.now();
    final walkIn = await desk.walkIn((
      name: 'Kemi Ade',
      day: DateTime(now.year, now.month, now.day),
      purpose: 'Delivery',
    ), partySize: 2);
    expect((walkIn.status, walkIn.partySize), ('waiting', 2));
    expect(c.read(frontDeskProvider).value!.first.id, walkIn.id);

    await expectLater(desk.find('NOPE-000'), throwsA(isA<VisitorRefused>()));
  });
}
