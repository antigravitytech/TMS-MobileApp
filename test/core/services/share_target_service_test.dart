import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sabi_pipu_tms/core/services/share_target_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel(ShareTargetService.methodChannelName);
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  test('shares read text, files and the tapped chat', () {
    final share = SharePayload.fromMap({
      'id': 's1',
      'contactId': 'ws:c1',
      'text': 'Agenda https://example.com/a',
      'files': [
        {
          'path': '/cache/shared_content/s1/0/Brief.pdf',
          'name': 'Brief.pdf',
          'mimeType': 'application/pdf',
          'size': 2048,
        },
        {'path': '/cache/shared_content/s1/1/photo.jpg'},
        {'name': 'no path'},
        'not a file',
      ],
    })!;
    expect(share.contactId, 'ws:c1');
    expect(share.text, 'Agenda https://example.com/a');
    expect(
      [for (final f in share.files) (f.name, f.mimeType, f.size)],
      [
        ('Brief.pdf', 'application/pdf', 2048),
        ('photo.jpg', 'application/octet-stream', 0),
      ],
    );
    expect(share.hasContent, isTrue);

    final tapped = SharePayload.fromMap({'id': 's2', 'contactId': ''})!;
    expect((tapped.contactId, tapped.hasContent), (null, false));
    expect(SharePayload.fromMap({'text': 'no id'}), isNull);
  });

  test('calls carry the shortcut fields and pending shares', () async {
    final calls = <MethodCall>[];
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return call.method == 'takePendingShares'
          ? [
              {'id': 's1', 'text': 'Hi'},
              {'broken': true},
            ]
          : null;
    });
    final service = ShareTargetService(supported: true);

    final pending = await service.takePending();
    expect([for (final s in pending) s.text], ['Hi']);
    await service.publishContactShortcut(
      contactId: 'ws:c1',
      shortName: 'Tunde',
      fullName: 'Tunde Bakare',
      avatarUrlOrBase64: 'iVBOR',
    );
    await service.removeContactShortcut('ws:c1');
    await service.removeAllContactShortcuts();
    expect(
      [for (final c in calls) c.method],
      [
        'takePendingShares',
        'publishContactShortcut',
        'removeContactShortcut',
        'removeAllContactShortcuts',
      ],
    );
    expect(calls[1].arguments, {
      'contactId': 'ws:c1',
      'shortName': 'Tunde',
      'fullName': 'Tunde Bakare',
      'avatar': 'iVBOR',
      'group': false,
    });
    expect(calls[2].arguments, {'contactId': 'ws:c1'});
  });

  test('without the platform code every call does nothing', () async {
    final service = ShareTargetService(supported: true);
    expect(await service.takePending(), isEmpty);
    expect(service.supported, isFalse);
    await service.publishContactShortcut(
      contactId: 'ws:c1',
      shortName: 'Tunde',
      fullName: 'Tunde Bakare',
    );

    final web = ShareTargetService(supported: false);
    expect(await web.takePending(), isEmpty);
    expect(await web.shares.isEmpty, isTrue);
  });

  test('only the share target copies are deleted', () async {
    final root = await Directory.systemTemp.createTemp('share_target_test');
    addTearDown(() => root.delete(recursive: true));
    final copy = File('${root.path}/shared_content/s1/0/Brief.pdf');
    await copy.create(recursive: true);
    final other = File('${root.path}/documents/Brief.pdf');
    await other.create(recursive: true);
    SharedFile file(File f) =>
        SharedFile(path: f.path, name: 'Brief.pdf', mimeType: '', size: 0);

    await ShareTargetService(
      supported: true,
    ).discardFiles([file(copy), file(other), file(File('${copy.path}.gone'))]);
    expect(copy.existsSync(), isFalse);
    expect(copy.parent.existsSync(), isFalse);
    expect(other.existsSync(), isTrue);
  });

  test('a share folder that still holds files is kept', () async {
    final root = await Directory.systemTemp.createTemp('share_target_test');
    addTearDown(() => root.delete(recursive: true));
    final sent = File('${root.path}/shared_content/s2/photo.png');
    final kept = File('${root.path}/shared_content/s2/notes.pdf');
    await sent.create(recursive: true);
    await kept.create(recursive: true);

    await ShareTargetService(supported: true).discardFiles([
      SharedFile(path: sent.path, name: 'photo.png', mimeType: '', size: 0),
    ]);
    expect(sent.existsSync(), isFalse);
    expect(kept.existsSync(), isTrue);
  });
}
