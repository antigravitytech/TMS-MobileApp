import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/services/speech_recognition_service.dart';

enum VoiceCapturePhase {
  starting,
  listening,
  finishing,
  complete,
  empty,
  unavailable,
  failed,
}

typedef VoiceCaptureState = ({
  VoiceCapturePhase phase,
  String transcript,
  double level,
});

final voiceCaptureProvider =
    NotifierProvider.autoDispose<VoiceCaptureController, VoiceCaptureState>(
      VoiceCaptureController.new,
    );

class VoiceCaptureController extends Notifier<VoiceCaptureState> {
  late SpeechRecognitionService _speech;
  Timer? _timeout;

  @override
  VoiceCaptureState build() {
    _speech = ref.watch(speechRecognitionServiceProvider);
    ref.onDispose(() {
      _timeout?.cancel();
      unawaited(_speech.cancel());
    });
    return (phase: VoiceCapturePhase.starting, transcript: '', level: 0);
  }

  /// Starts listening. [dictation] allows longer pauses and sessions for
  /// free-form text such as notes; otherwise short search phrases are expected.
  Future<void> start({bool dictation = false}) async {
    if (_timeout?.isActive == true) return;
    state = (phase: VoiceCapturePhase.starting, transcript: '', level: 0);
    _timeout = Timer(Duration(seconds: dictation ? 70 : 40), () {
      unawaited(_speech.cancel());
      _finish(VoiceCapturePhase.failed);
    });
    await _speech.listen(_handleEvent, dictation: dictation);
  }

  Future<void> stop() async {
    if (state.phase != VoiceCapturePhase.listening) return;
    _phase(VoiceCapturePhase.finishing);
    await _speech.stop();
  }

  void _handleEvent(SpeechEvent event) {
    if (!ref.mounted) return;
    switch (event) {
      case SpeechTranscript(:final words):
        final transcript = words.trim();
        if (transcript.isNotEmpty) {
          state = (
            phase: state.phase,
            transcript: transcript,
            level: state.level,
          );
        }
      case SpeechVolume(:final level):
        if (state.phase == VoiceCapturePhase.listening) {
          state = (
            phase: state.phase,
            transcript: state.transcript,
            level: level,
          );
        }
      case SpeechStatusChanged(:final status):
        switch (status) {
          case SpeechStatus.listening:
            _phase(VoiceCapturePhase.listening);
          case SpeechStatus.finishing:
            _phase(VoiceCapturePhase.finishing);
          case SpeechStatus.done:
            _finish(
              state.transcript.isEmpty
                  ? VoiceCapturePhase.empty
                  : VoiceCapturePhase.complete,
            );
          case SpeechStatus.unavailable:
            _finish(VoiceCapturePhase.unavailable);
          case SpeechStatus.failed:
            _finish(VoiceCapturePhase.failed);
        }
    }
  }

  void _phase(VoiceCapturePhase phase) =>
      state = (phase: phase, transcript: state.transcript, level: 0);

  void _finish(VoiceCapturePhase phase) {
    _timeout?.cancel();
    _phase(phase);
  }
}
