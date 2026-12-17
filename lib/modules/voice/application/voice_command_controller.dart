import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/environment.dart';
import '../../authentication/application/account_session.dart';
import '../../workspace/application/active_workspace_kind.dart';
import '../data/voice_repository.dart';
import '../domain/voice_command.dart';

/// Where the voice command sheet is: listening, working out what was
/// said, or showing why nothing could be opened.
enum VoicePhase { listening, resolving, unmatched, failed, done }

typedef VoiceCommandState = ({
  VoicePhase phase,
  String transcript,
  VoiceCommand? command,
  Object? error,
});

final voiceCommandProvider =
    NotifierProvider.autoDispose<VoiceCommandController, VoiceCommandState>(
      VoiceCommandController.new,
    );

class VoiceCommandController extends Notifier<VoiceCommandState> {
  int _request = 0;

  @override
  VoiceCommandState build() {
    // Keeps the catalog loading while the sheet listens, so it's ready to
    // check the answer and for the page that opens next.
    ref.listen(voiceCatalogProvider, (_, _) {});
    return _listening;
  }

  static const VoiceCommandState _listening = (
    phase: VoicePhase.listening,
    transcript: '',
    command: null,
    error: null,
  );

  /// Listens again after a miss or a failure.
  void listenAgain() {
    _request++;
    state = _listening;
  }

  /// Sends what was said and checks the answer against the app's catalog.
  /// [locale] is the app language, for the reply and any question back.
  Future<void> submit(String transcript, {required String locale}) async {
    final said = transcript.trim();
    if (said.isEmpty) return;
    final request = ++_request;
    state = (
      phase: VoicePhase.resolving,
      transcript: said,
      command: null,
      error: null,
    );
    try {
      final catalog = await ref.read(voiceCatalogProvider.future);
      final answer = await guardSession(
        ref,
        () => ref
            .read(voiceRepositoryProvider)
            .resolve(
              VoiceRequest(
                transcript: said,
                locale: locale,
                now: DateTime.now(),
              ),
            ),
      );
      if (!ref.mounted || request != _request) return;
      final command = catalog.check(
        answer,
        kind: ref.read(activeWorkspaceKindProvider)?.name,
        live: ref.read(environmentProvider).isLive,
      );
      state = (
        phase: command.matched ? VoicePhase.done : VoicePhase.unmatched,
        transcript: said,
        command: command,
        error: null,
      );
    } catch (error) {
      if (!ref.mounted || request != _request) return;
      state = (
        phase: VoicePhase.failed,
        transcript: said,
        command: null,
        error: error,
      );
    }
  }
}
