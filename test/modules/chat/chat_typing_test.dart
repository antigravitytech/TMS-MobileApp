import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sabi_pipu_tms/modules/chat/application/realtime.dart';

void main() {
  const ada = (id: 'u-ada', name: 'Ada Obi', photo: null);
  const tunde = (id: 'u-tunde', name: 'Tunde Bello', photo: null);

  test('reads a typist from a realtime user or message sender', () {
    expect(
      chatTypist({'id': 'u-ada', 'first_name': 'Ada', 'last_name': 'Obi'}),
      ada,
    );
    expect(
      chatTypist({
        'id': 'u-x',
        'email': 'x@example.test',
        'photo': 'https://p',
      }),
      (id: 'u-x', name: 'x@example.test', photo: 'https://p'),
    );
    expect(chatTypist({'first_name': 'No id'}), isNull);
    expect(chatTypist(null), isNull);
  });

  test('typists show until their expiry or a stop', () async {
    final c = ProviderContainer.test();
    final provider = conversationTypingProvider('c1');
    final sub = c.listen(provider, (_, _) {});
    addTearDown(sub.close);
    final typing = c.read(provider.notifier);
    DateTime soon() => DateTime.now().add(const Duration(milliseconds: 60));

    typing.update(ada, typing: true, expiry: soon());
    // No expiry from the server: the 6 second default applies.
    typing.update(tunde, typing: true);
    expect(c.read(provider), [ada, tunde]);

    // Typing again keeps their place.
    typing.update(ada, typing: true, expiry: soon());
    expect(c.read(provider), [ada, tunde]);

    await Future<void>.delayed(const Duration(milliseconds: 120));
    expect(c.read(provider), [tunde]);

    typing.update(tunde, typing: false);
    expect(c.read(provider), isEmpty);
  });
}
