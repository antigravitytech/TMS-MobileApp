import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:speech_to_text/speech_to_text.dart';

final speechRecognitionServiceProvider = Provider<SpeechRecognitionService>(
  (_) => _PlatformSpeechRecognition(),
);

enum SpeechStatus { listening, finishing, done, unavailable, failed }

sealed class SpeechEvent {
  const SpeechEvent();
}

class SpeechStatusChanged extends SpeechEvent {
  const SpeechStatusChanged(this.status);
  final SpeechStatus status;
}

class SpeechTranscript extends SpeechEvent {
  const SpeechTranscript(this.words);
  final String words;
}

class SpeechVolume extends SpeechEvent {
  const SpeechVolume(this.level);
  final double level;
}

abstract interface class SpeechRecognitionService {
  Future<void> listen(
    void Function(SpeechEvent) onEvent, {
    bool dictation = false,
  });
  Future<void> stop();
  Future<void> cancel();
}

class _PlatformSpeechRecognition implements SpeechRecognitionService {
  final _speech = SpeechToText();
  void Function(SpeechEvent)? _onEvent;
  Future<void>? _cancellation;
  Future<bool>? _initialization;
  bool _ready = false;
  int _session = 0;

  Future<bool> _initialize() async {
    try {
      return _ready = await _speech.initialize(
        options: [SpeechToText.androidNoBluetooth],
        onStatus: (status) {
          switch (status) {
            case SpeechToText.listeningStatus:
              _onEvent?.call(const SpeechStatusChanged(SpeechStatus.listening));
            case SpeechToText.notListeningStatus:
              _onEvent?.call(const SpeechStatusChanged(SpeechStatus.finishing));
            case SpeechToText.doneStatus:
              _complete(SpeechStatus.done);
          }
        },
        onError: (error) {
          _complete(switch (error.errorMsg) {
            'error_no_match' || 'error_speech_timeout' => SpeechStatus.done,
            'error_permission' ||
            'error_audio_error' => SpeechStatus.unavailable,
            _ => SpeechStatus.failed,
          });
        },
      );
    } finally {
      if (!_ready) _initialization = null;
    }
  }

  @override
  Future<void> listen(
    void Function(SpeechEvent) onEvent, {
    bool dictation = false,
  }) async {
    final session = ++_session;
    try {
      await _cancellation;
      if (_session != session) return;
      final available = await (_initialization ??= _initialize());
      if (_session != session) return;
      _onEvent = onEvent;
      if (!available) {
        _complete(SpeechStatus.unavailable);
        return;
      }

      await _speech.listen(
        onResult: (result) {
          if (_onEvent == onEvent) {
            onEvent(SpeechTranscript(result.recognizedWords));
          }
        },
        onSoundLevelChange: (level) {
          if (_onEvent == onEvent && level.isFinite) {
            onEvent(SpeechVolume((level / 12).clamp(0.0, 1.0)));
          }
        },
        listenOptions: SpeechListenOptions(
          listenMode: dictation ? ListenMode.dictation : ListenMode.search,
          cancelOnError: true,
          pauseFor: Duration(seconds: dictation ? 5 : 3),
          listenFor: Duration(seconds: dictation ? 60 : 30),
        ),
      );
    } catch (_) {
      if (_session == session) {
        _onEvent = null;
        onEvent(const SpeechStatusChanged(SpeechStatus.failed));
      }
    }
  }

  void _complete(SpeechStatus status) {
    final listener = _onEvent;
    _onEvent = null;
    listener?.call(SpeechStatusChanged(status));
  }

  @override
  Future<void> stop() async {
    try {
      await _speech.stop();
    } catch (_) {
      _complete(SpeechStatus.failed);
    }
  }

  @override
  Future<void> cancel() {
    _session++;
    _onEvent = null;
    return _cancellation = _cancel();
  }

  Future<void> _cancel() async {
    if (!_ready) return;
    try {
      await _speech.cancel();
    } catch (_) {
      // The native session may already have ended when the sheet closes.
    }
  }
}
