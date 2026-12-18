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

  group('playback', () {
    late _FakePlayer player;
    late ProviderContainer c;
    setUp(() {
      player = _FakePlayer();
      c = ProviderContainer.test(
        overrides: [voicePlayerProvider.overrideWithValue(player)],
      );
    });

    test('pauses, resumes and plays a finished note again', () async {
      final sub = c.listen(voicePlaybackProvider, (_, _) {});
      addTearDown(sub.close);
      final voice = c.read(voicePlaybackProvider.notifier);

      await voice.toggle('https://b2/a');
      expect(player.played, ['https://b2/a']);
      player.position$.add(const Duration(seconds: 2));
      await Future<void>.delayed(Duration.zero);
      await voice.toggle('https://b2/a');
      expect(c.read(voicePlaybackProvider).playing, isFalse);
      await voice.toggle('https://b2/a');
      expect(player.resumed, 1);

      player.completed$.add(null);
      await Future<void>.delayed(Duration.zero);
      expect(c.read(voicePlaybackProvider).playing, isFalse);
      await voice.toggle('https://b2/a');
      expect(player.played, ['https://b2/a', 'https://b2/a']);
    });

    test('a failed load retries once with a fresh link', () async {
      final sub = c.listen(voicePlaybackProvider, (_, _) {});
      addTearDown(sub.close);
      player.failing = {'https://b2/old'};
      await c
          .read(voicePlaybackProvider.notifier)
          .toggle('https://b2/old', refresh: () async => 'https://b2/new');
      expect(player.played, ['https://b2/old', 'https://b2/new']);
      final state = c.read(voicePlaybackProvider);
      expect((state.url, state.playing), ('https://b2/new', true));
    });

    test('gives up when the fresh link fails too', () async {
      final sub = c.listen(voicePlaybackProvider, (_, _) {});
      addTearDown(sub.close);
      player.failing = {'https://b2/old', 'https://b2/new'};
      await expectLater(
        c
            .read(voicePlaybackProvider.notifier)
            .toggle('https://b2/old', refresh: () async => 'https://b2/new'),
        throwsA(isA<StateError>()),
      );
      expect(c.read(voicePlaybackProvider).playing, isFalse);
    });

    test('keeps playing when no bubble is watching', () async {
      final sub = c.listen(voicePlaybackProvider, (_, _) {});
      await c.read(voicePlaybackProvider.notifier).toggle('https://b2/a');
      sub.close();
      await Future<void>.delayed(Duration.zero);
      expect(player.paused, 0);
      expect(c.read(voicePlaybackProvider).playing, isTrue);
    });
  });
}

class _FakePlayer implements VoicePlayer {
  final played = <String>[];
  var failing = <String>{};
  var resumed = 0, paused = 0;
  final position$ = StreamController<Duration>.broadcast();
  final completed$ = StreamController<void>.broadcast();

  @override
  Future<void> play(String url) async {
    played.add(url);
    if (failing.contains(url)) throw StateError('Failed to set source');
  }

  @override
  Future<void> pause() async => paused++;
  @override
  Future<void> resume() async => resumed++;
  @override
  Stream<Duration> get position => position$.stream;
  @override
  Stream<Duration> get duration => const Stream.empty();
  @override
  Stream<void> get completed => completed$.stream;
  @override
  void dispose() {}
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
