import 'dart:async';
import 'dart:io';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';

typedef RecordedFile = ({String name, String path, int size});

/// Records voice notes to an AAC file and reports the input level.
abstract interface class VoiceRecorder {
  /// Starts recording; false when the microphone isn't allowed.
  Future<bool> start();

  /// Input level from 0 (silence) to 1 while recording.
  Stream<double> get levels;

  /// Stops and returns the file, or null when nothing was recorded.
  Future<RecordedFile?> stop();

  /// Stops and discards the recording.
  Future<void> cancel();

  void dispose();
}

/// Plays one voice note at a time from a URL.
abstract interface class VoicePlayer {
  Future<void> play(String url);
  Future<void> pause();
  Future<void> resume();
  Stream<Duration> get position;
  Stream<Duration> get duration;
  Stream<void> get completed;
  void dispose();
}

final voiceRecorderProvider = Provider.autoDispose<VoiceRecorder>((ref) {
  final recorder = _PlatformRecorder();
  ref.onDispose(recorder.dispose);
  return recorder;
});

final voicePlayerProvider = Provider<VoicePlayer>((ref) {
  final player = _PlatformPlayer();
  ref.onDispose(player.dispose);
  return player;
});

class _PlatformRecorder implements VoiceRecorder {
  final _recorder = AudioRecorder();
  String? _path;

  @override
  Future<bool> start() async {
    if (!await _recorder.hasPermission()) return false;
    final dir = await getTemporaryDirectory();
    final path =
        '${dir.path}/voice-note-${DateTime.now().millisecondsSinceEpoch}.m4a';
    await _recorder.start(
      const RecordConfig(encoder: AudioEncoder.aacLc, numChannels: 1),
      path: path,
    );
    _path = path;
    return true;
  }

  @override
  Stream<double> get levels => _recorder
      .onAmplitudeChanged(const Duration(milliseconds: 90))
      // dBFS runs from about -60 (quiet) to 0 (loud).
      .map((a) => ((a.current + 60) / 60).clamp(0.0, 1.0));

  @override
  Future<RecordedFile?> stop() async {
    final path = await _recorder.stop() ?? _path;
    _path = null;
    if (path == null) return null;
    final file = File(path);
    if (!file.existsSync()) return null;
    return (
      name: file.uri.pathSegments.last,
      path: path,
      size: file.lengthSync(),
    );
  }

  @override
  Future<void> cancel() async {
    _path = null;
    await _recorder.cancel();
  }

  @override
  void dispose() => unawaited(_recorder.dispose());
}

class _PlatformPlayer implements VoicePlayer {
  // Stop, not release, at the end: a finished note stays loaded at the
  // start, so playing it again (or a late "resume") still works.
  final _player = AudioPlayer()..setReleaseMode(ReleaseMode.stop);

  @override
  Future<void> play(String url) => _player.play(UrlSource(url));
  @override
  Future<void> pause() => _player.pause();
  @override
  Future<void> resume() => _player.resume();
  @override
  Stream<Duration> get position => _player.onPositionChanged;
  @override
  Stream<Duration> get duration => _player.onDurationChanged;
  @override
  Stream<void> get completed => _player.onPlayerComplete;
  @override
  void dispose() => unawaited(_player.dispose());
}
