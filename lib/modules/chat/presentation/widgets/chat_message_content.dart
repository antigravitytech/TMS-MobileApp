part of '../conversation_screen.dart';

/// The card a task created from chat posts.
class _TaskCard extends StatelessWidget {
  const _TaskCard(this.task);
  final ChatTaskBrief task;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(10),
    decoration: BoxDecoration(
      color: context.panel,
      border: Border.all(color: context.outline),
      borderRadius: BorderRadius.circular(14),
    ),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 6,
      children: [
        _TaskReference(task),
        Text(task.title, style: const TextStyle(fontWeight: FontWeight.w700)),
      ],
    ),
  );
}

/// A poll: tap an option to vote; bars show the share of votes.
class _PollCard extends StatelessWidget {
  const _PollCard({required this.poll, required this.onVote});
  final ChatPoll poll;
  final ValueChanged<String>? onVote;

  @override
  Widget build(BuildContext context) {
    final total = poll.totalVotes;
    return ConstrainedBox(
      constraints: const BoxConstraints(minWidth: 220),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 6,
        children: [
          Row(
            spacing: 6,
            children: [
              Icon(TmsIcons.poll, size: 16, color: context.lavender),
              Expanded(
                child: Text(
                  poll.question,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
          for (final option in poll.options)
            _PollOption(
              option: option,
              share: total == 0 ? 0 : option.votes / total,
              mine: poll.myVotes.contains(option.id),
              multiple: poll.multiple,
              onTap: poll.closed || onVote == null
                  ? null
                  : () => onVote!(option.id),
            ),
          Text(
            [
              context.plural('chat.poll_votes', total),
              if (poll.multiple) context.tr('chat.poll_pick_many'),
              if (poll.closed) context.tr('chat.poll_closed'),
            ].join(' · '),
            style: TextStyle(fontSize: 11, color: context.muted),
          ),
        ],
      ),
    );
  }
}

class _PollOption extends StatelessWidget {
  const _PollOption({
    required this.option,
    required this.share,
    required this.mine,
    required this.multiple,
    required this.onTap,
  });
  final ChatPollOption option;
  final double share;
  final bool mine, multiple;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    selected: mine,
    button: onTap != null,
    child: InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          border: Border.all(
            color: mine ? DesignColor.purple : context.outline,
          ),
          borderRadius: BorderRadius.circular(10),
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          children: [
            Positioned.fill(
              child: FractionallySizedBox(
                alignment: AlignmentDirectional.centerStart,
                widthFactor: share,
                child: ColoredBox(
                  color: DesignColor.purple.withValues(alpha: .18),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              child: Row(
                spacing: 8,
                children: [
                  Icon(
                    mine
                        ? TmsIcons.checkCircleFilled
                        : (multiple
                              ? TmsIcons.checkSquare
                              : TmsIcons.checkCircle),
                    size: 16,
                    color: mine ? DesignColor.purple : context.muted,
                  ),
                  Expanded(child: Text(option.label)),
                  Text(
                    '${option.votes}',
                    style: TextStyle(fontSize: 12, color: context.muted),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// A voice note: play/pause, a waveform that fills as it plays, and time.
class _VoiceNote extends ConsumerWidget {
  const _VoiceNote(this.note, {this.refresh});
  final ChatAttachment note;
  final Future<String?> Function()? refresh;

  /// A steady waveform per note; the API sends no level data.
  static List<double> shape(String seed) {
    var hash = seed.codeUnits.fold(17, (a, b) => (a * 31 + b) & 0x7fffffff);
    return [
      for (var i = 0; i < 32; i++)
        () {
          hash = (hash * 1103515245 + 12345) & 0x7fffffff;
          final wave = .5 + .35 * math.sin(i / 3);
          return (.25 + .75 * (hash % 100) / 100) * wave + .15;
        }(),
    ];
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final url = note.url;
    final playback = ref.watch(voicePlaybackProvider);
    final current = url != null && playback.url == url;
    final playing = current && playback.playing;
    final total = current ? playback.duration : Duration.zero;
    final progress = current && total > Duration.zero
        ? playback.position.inMilliseconds / total.inMilliseconds
        : 0.0;
    return SizedBox(
      width: 230,
      child: Row(
        spacing: 8,
        children: [
          IconButton.filled(
            tooltip: context.tr(
              playing ? 'chat.pause_voice_message' : 'chat.play_voice_message',
            ),
            onPressed: url == null
                ? null
                : () => ref
                      .read(voicePlaybackProvider.notifier)
                      .toggle(url, refresh: refresh)
                      .catchError((Object _) {
                        if (context.mounted) {
                          designToast(
                            context,
                            context.tr('chat.playback_failed'),
                          );
                        }
                      }),
            style: IconButton.styleFrom(
              backgroundColor: DesignColor.purple,
              foregroundColor: DesignColor.ink,
              fixedSize: const Size(38, 38),
            ),
            icon: Icon(
              playing ? TmsIcons.pauseFilled : TmsIcons.playFilled,
              size: 20,
            ),
          ),
          Expanded(
            child: _Waveform(
              levels: shape(url ?? note.name),
              progress: progress.clamp(0.0, 1.0),
              active: context.lavender,
              idle: context.muted.withValues(alpha: .55),
              height: 26,
            ),
          ),
          Text(
            _voiceClock(
              current && playback.position > Duration.zero
                  ? playback.position
                  : total,
            ),
            style: TextStyle(
              fontSize: 11,
              color: context.muted,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}
