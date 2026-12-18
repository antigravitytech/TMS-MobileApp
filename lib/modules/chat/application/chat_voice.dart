import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show KeepAliveLink;

import '../../../core/services/voice_note_service.dart';

/// A voice note being recorded: how long so far and recent input levels.
typedef VoiceRecording = ({Duration elapsed, List<double> levels});

enum VoiceStartResult { started, denied, failed }

/// Records a voice note in the composer. Null while not recording.
final voiceRecordingProvider =
    NotifierProvider.autoDispose<VoiceRecordingController, VoiceRecording?>(
      VoiceRecordingController.new,
    );

class VoiceRecordingController extends Notifier<VoiceRecording?> {
  static const bars = 36;
  late VoiceRecorder _recorder;
  StreamSubscription<double>? _levels;
  Timer? _clock;

  @override
  VoiceRecording? build() {
    _recorder = ref.watch(voiceRecorderProvider);
    ref.onDispose(_stopTracking);
    return null;
  }

  Future<VoiceStartResult> start() async {
    if (state != null) return VoiceStartResult.started;
    try {
      if (!await _recorder.start()) return VoiceStartResult.denied;
    } catch (_) {
      return VoiceStartResult.failed;
    }
    if (!ref.mounted) return VoiceStartResult.failed;
    state = (elapsed: Duration.zero, levels: const []);
    _levels = _recorder.levels.listen((level) {
      final current = state;
      if (current == null) return;
      final levels = [...current.levels, level];
      state = (
        elapsed: current.elapsed,
        levels: levels.length > bars
            ? levels.sublist(levels.length - bars)
            : levels,
      );
    });
    _clock = Timer.periodic(const Duration(seconds: 1), (_) {
      final current = state;
      if (current == null) return;
      final elapsed = current.elapsed + const Duration(seconds: 1);
      state = (elapsed: elapsed, levels: current.levels);
    });
    return VoiceStartResult.started;
  }

  /// Stops and returns the recording to send, or null if it was empty.
  Future<RecordedFile?> finish() async {
    if (state == null) return null;
    _stopTracking();
    state = null;
    try {
      return await _recorder.stop();
    } catch (_) {
      return null;
    }
  }

  Future<void> cancel() async {
    if (state == null) return;
    _stopTracking();
    state = null;
    await _recorder.cancel();
  }

  void _stopTracking() {
    _clock?.cancel();
    unawaited(_levels?.cancel());
  }
}

/// Which voice note is playing, and how far along it is.
typedef VoicePlayback = ({
  String? url,
  bool playing,
  Duration position,
  Duration duration,
});

final voicePlaybackProvider =
    NotifierProvider.autoDispose<VoicePlaybackController, VoicePlayback>(
      VoicePlaybackController.new,
    );

class VoicePlaybackController extends Notifier<VoicePlayback> {
  late VoicePlayer _player;

  /// Held while a note plays, so it keeps playing when its bubble scrolls
  /// out of view and no widget is watching.
  KeepAliveLink? _playing;

  @override
  VoicePlayback build() {
    _player = ref.watch(voicePlayerProvider);
    final subscriptions = [
      _player.position.listen((p) => _set(position: p)),
      _player.duration.listen((d) => _set(duration: d)),
      _player.completed.listen(
        (_) => _set(playing: false, position: Duration.zero),
      ),
    ];
    ref.onDispose(() {
      for (final s in subscriptions) {
        unawaited(s.cancel());
      }
      unawaited(_player.pause());
    });
    return (
      url: null,
      playing: false,
      position: Duration.zero,
      duration: Duration.zero,
    );
  }

  void _set({
    String? url,
    bool? playing,
    Duration? position,
    Duration? duration,
  }) {
    if (!ref.mounted) return;
    state = (
      url: url ?? state.url,
      playing: playing ?? state.playing,
      position: position ?? state.position,
      duration: duration ?? state.duration,
    );
    if (state.playing) {
      _playing ??= ref.keepAlive();
    } else {
      _playing?.close();
      _playing = null;
    }
  }

  /// Plays [url], or pauses it when it is the one playing. If it can't be
  /// loaded, [refresh] may fetch a fresh link (attachment links are signed
  /// and expire), and it tries once more before giving up.
  Future<void> toggle(String url, {Future<String?> Function()? refresh}) async {
    if (state.url == url && state.playing) {
      _set(playing: false);
      await _player.pause();
      return;
    }
    final resume = state.url == url && state.position > Duration.zero;
    _set(
      url: url,
      playing: true,
      position: resume ? state.position : Duration.zero,
      duration: resume ? state.duration : Duration.zero,
    );
    try {
      resume ? await _player.resume() : await _player.play(url);
    } catch (_) {
      final next = await _fresh(refresh) ?? url;
      if (!ref.mounted) return;
      _set(url: next, playing: true, position: Duration.zero);
      try {
        await _player.play(next);
      } catch (_) {
        _set(playing: false, position: Duration.zero, duration: Duration.zero);
        rethrow;
      }
    }
  }

  static Future<String?> _fresh(Future<String?> Function()? refresh) async {
    try {
      return await refresh?.call();
    } catch (_) {
      return null;
    }
  }
}
