import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sabi_pipu_tms/shared/design/tms_icons.dart';
import 'package:sabi_pipu_tms/shared/widgets/tms_avatar.dart';
import 'package:sabi_pipu_tms/theme/tms_theme.dart';

void main() {
  Future<void> show(WidgetTester tester, TmsAvatar avatar) => tester.pumpWidget(
    MaterialApp(
      theme: TmsTheme.dark,
      home: Scaffold(body: Center(child: avatar)),
    ),
  );

  // A 1×1 transparent PNG.
  final pixel = base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNkYAAAAAYAAjCB0C8AAAAASUVORK5CYII=',
  );

  testWidgets('shows the initials of a name without a photo', (tester) async {
    await show(tester, const TmsAvatar(name: 'Ada Obi'));
    expect(find.text('AO'), findsOneWidget);
    expect(find.byType(Image), findsNothing);
  });

  testWidgets('shows a person glyph when nothing identifies them', (
    tester,
  ) async {
    await show(tester, const TmsAvatar());
    expect(find.byIcon(TmsIcons.person), findsOneWidget);

    await show(tester, const TmsAvatar(name: '  ', initials: ' '));
    expect(find.byIcon(TmsIcons.person), findsOneWidget);
  });

  testWidgets('given initials win over the name', (tester) async {
    await show(tester, const TmsAvatar(name: 'Ibrahim Musa', initials: 'IM'));
    expect(find.text('IM'), findsOneWidget);
  });

  testWidgets('shows a picked photo', (tester) async {
    await show(tester, TmsAvatar(name: 'Ada Obi', bytes: pixel));
    await tester.pumpAndSettle();
    final image = tester.widget<Image>(find.byType(Image));
    expect((image.image as ResizeImage).imageProvider, isA<MemoryImage>());
  });

  test('only https photo addresses load', () {
    expect(
      TmsAvatar.photoUrl(' https://cdn.example.test/a.png '),
      'https://cdn.example.test/a.png',
    );
    for (final bad in [
      null,
      '',
      'http://cdn.example.test/a.png',
      'file:///data/a.png',
      'https://',
      'not a url',
    ]) {
      expect(TmsAvatar.photoUrl(bad), isNull, reason: '$bad');
    }
    expect(TmsAvatar.imageOf(photo: 'http://x.test/a.png'), isNull);
    expect(
      TmsAvatar.imageOf(photo: 'https://x.test/a.png'),
      isA<NetworkImage>(),
    );
  });

  testWidgets('keeps the initials when the photo fails to load', (
    tester,
  ) async {
    // Tests can't reach the network, so the photo errors.
    await show(
      tester,
      const TmsAvatar(name: 'Ada Obi', photo: 'https://cdn.example.test/a.png'),
    );
    await tester.pumpAndSettle();
    expect(find.text('AO'), findsOneWidget);
  });
}
