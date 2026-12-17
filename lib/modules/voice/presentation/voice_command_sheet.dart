import 'package:easy_localization/easy_localization.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../l10n/network_failure_localization.dart';
import '../../../shared/design/design_tokens.dart';
import '../../../shared/design/design_widgets.dart';
import '../../../shared/design/tms_icons.dart';
import '../../../shared/voice_capture/voice_capture_sheet.dart';
import '../../authentication/domain/account.dart';
import '../application/voice_command_controller.dart';
import '../domain/voice_command.dart';
import 'voice_command_runner.dart';

/// The home mic: listens to what the person wants to do, works out where
/// that is, and takes them there.
class VoiceCommandButton extends ConsumerWidget {
  const VoiceCommandButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => IconButton.filledTonal(
    onPressed: () => openVoiceCommand(context, ref),
    tooltip: context.tr('voice.title'),
    icon: const Icon(TmsIcons.microphone, size: 18),
    style: IconButton.styleFrom(
      foregroundColor: context.lavender,
      backgroundColor: DesignColor.purple.withValues(alpha: .18),
      minimumSize: const Size.square(40),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ),
  );
}

/// Opens the voice sheet, then carries out what it resolved to.
Future<void> openVoiceCommand(BuildContext context, WidgetRef ref) async {
  final command = await designSheet<VoiceCommand>(
    context,
    title: context.tr('voice.title'),
    builder: (_) => const VoiceCommandSheet(),
  );
  if (command != null && context.mounted) {
    await runVoiceCommand(context, ref, command);
  }
}

class VoiceCommandSheet extends ConsumerWidget {
  const VoiceCommandSheet({super.key});

  static const _copy = (
    title: 'voice.title',
    prompt: 'voice.prompt',
    finishing: 'voice.finishing',
    unavailable: 'voice.unavailable',
    failed: 'voice.capture_failed',
  );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final voice = ref.watch(voiceCommandProvider);
    final actions = ref.read(voiceCommandProvider.notifier);
    ref.listen(voiceCommandProvider, (_, next) {
      if (next.phase == VoicePhase.done &&
          ModalRoute.isCurrentOf(context) == true) {
        Navigator.of(context).pop(next.command);
      }
    });
    return AnimatedSize(
      duration: DesignMotion.duration(context, DesignMotion.fast),
      alignment: Alignment.topCenter,
      child: switch (voice.phase) {
        VoicePhase.listening => VoiceCaptureSheet(
          copy: _copy,
          onComplete: (words) =>
              actions.submit(words, locale: context.locale.languageCode),
        ),
        VoicePhase.resolving || VoicePhase.done => _Working(voice.transcript),
        VoicePhase.unmatched || VoicePhase.failed => _Miss(
          transcript: voice.transcript,
          message: voice.phase == VoicePhase.failed
              ? _failure(context, voice.error)
              : voice.command?.message ?? context.tr('voice.no_match'),
          onRetry: actions.listenAgain,
        ),
      },
    );
  }

  static String _failure(BuildContext context, Object? error) =>
      error is AccountFailure
      ? error.type.localizedMessage(context)
      : context.tr('voice.failed');
}

/// What was heard, while the backend works out where it leads.
class _Working extends StatelessWidget {
  const _Working(this.transcript);
  final String transcript;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    spacing: 14,
    children: [
      const SizedBox(height: 8),
      const SizedBox.square(
        dimension: 36,
        child: CircularProgressIndicator(strokeWidth: 3),
      ),
      Semantics(
        liveRegion: true,
        child: Text(
          context.tr('voice.working'),
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.titleMedium,
        ),
      ),
      _Heard(transcript),
      const SizedBox(height: 8),
    ],
  );
}

/// Nothing to open: the backend's question or reason, and ways on.
class _Miss extends StatelessWidget {
  const _Miss({
    required this.transcript,
    required this.message,
    required this.onRetry,
  });

  final String transcript, message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    spacing: 14,
    children: [
      Icon(TmsIcons.sparkles, size: 32, color: context.lavender),
      Semantics(
        liveRegion: true,
        child: Text(
          message,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.titleMedium,
        ),
      ),
      if (transcript.isNotEmpty) _Heard(transcript),
      Wrap(
        alignment: WrapAlignment.center,
        spacing: 12,
        runSpacing: 8,
        children: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(context.tr('search.cancel')),
          ),
          if (transcript.isNotEmpty)
            OutlinedButton(
              onPressed: () => Navigator.of(context).pop(
                VoiceCommand(
                  destination: 'search',
                  params: {'query': transcript},
                  matched: true,
                ),
              ),
              child: Text(context.tr('voice.search_instead')),
            ),
          FilledButton(
            onPressed: onRetry,
            child: Text(context.tr('workspaces.try_again')),
          ),
        ],
      ),
    ],
  );
}

class _Heard extends StatelessWidget {
  const _Heard(this.transcript);
  final String transcript;

  @override
  Widget build(BuildContext context) => Text(
    context.tr('voice.heard', namedArgs: {'words': transcript}),
    textAlign: TextAlign.center,
    maxLines: 4,
    overflow: TextOverflow.ellipsis,
    style: TextStyle(color: context.muted),
  );
}
