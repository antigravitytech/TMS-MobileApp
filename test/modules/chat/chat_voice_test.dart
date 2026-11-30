import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sabi_pipu_tms/core/services/voice_note_service.dart';
import 'package:sabi_pipu_tms/modules/chat/application/chat_voice.dart';

void main() {
  test('recording tracks levels and returns the file to send', () async {
    final recorder = _FakeRecorder();
    final c = ProviderContainer.test(
      overrides: [voiceRecorderProvider.overrideWithValue(recorder)],
    );
    final sub = c.listen(voiceRecordingProvider, (_, _) {});
    addTearDown(sub.close);
    final voice = c.read(voiceRecordingProvider.notifier);

    expect(await voice.start(), VoiceStartResult.started);
    recorder.levels$.add(.4);
    recorder.levels$.add(.9);
    await Future<void>.delayed(Duration.zero);
    expect(c.read(voiceRecordingProvider)?.levels, [.4, .9]);

    final file = await voice.finish();
    expect(file?.name, 'note.m4a');
    expect(c.read(voiceRecordingProvider), isNull);

    await voice.start();
    await voice.cancel();
    expect(recorder.cancelled, isTrue);
    expect(c.read(voiceRecordingProvider), isNull);
  });

  test('a denied microphone does not start recording', () async {
    final c = ProviderContainer.test(
      overrides: [
        voiceRecorderProvider.overrideWithValue(_FakeRecorder(allowed: false)),
      ],
    );
    final sub = c.listen(voiceRecordingProvider, (_, _) {});
    addTearDown(sub.close);
    expect(
      await c.read(voiceRecordingProvider.notifier).start(),
      VoiceStartResult.denied,
    );
    expect(c.read(voiceRecordingProvider), isNull);
  });
}

class _FakeRecorder implements VoiceRecorder {
  _FakeRecorder({this.allowed = true});
  final bool allowed;
  final levels$ = StreamController<double>.broadcast();
  var cancelled = false;

  @override
  Future<bool> start() async => allowed;
  @override
  Stream<double> get levels => levels$.stream;
  @override
  Future<RecordedFile?> stop() async =>
      (name: 'note.m4a', path: '/tmp/note.m4a', size: 2048);
  @override
  Future<void> cancel() async => cancelled = true;
  @override
  void dispose() {}
}
