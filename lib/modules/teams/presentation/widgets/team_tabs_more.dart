part of 'team_tabs.dart';

class TeamMetricsTab extends StatelessWidget {
  const TeamMetricsTab({super.key, required this.stats});
  final TeamStats stats;

  @override
  Widget build(BuildContext context) {
    final locale = context.locale.toString();
    final pct = NumberFormat.percentPattern(locale);
    final tiles = [
      (
        context.tr('teams.detail.metric.completed_month'),
        NumberFormat.decimalPattern(locale).format(stats.completedMonth),
        DesignColor.green,
      ),
      (
        context.tr('teams.detail.metric.on_time'),
        pct.format(stats.onTime / 100),
        DesignColor.purple,
      ),
      (
        context.tr('teams.detail.metric.first_time'),
        pct.format(stats.firstTime / 100),
        DesignColor.amber,
      ),
      (
        context.tr('teams.detail.metric.review_rounds'),
        NumberFormat('0.0', locale).format(stats.reworkRounds),
        DesignColor.rose,
      ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 10,
      children: [
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          childAspectRatio: 1.6,
          children: [
            for (final (label, value, color) in tiles)
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: context.outline),
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    stops: const [0, .6],
                    colors: [
                      Color.alphaBlend(
                        color.withValues(alpha: .14),
                        context.panel,
                      ),
                      context.panel,
                    ],
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      label,
                      style: TextStyle(color: context.muted, fontSize: 12),
                    ),
                    Text(
                      value,
                      style: const TextStyle(
                        fontSize: 26,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -.5,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: TextButton.icon(
            onPressed: () => TmsRoute.performance.open(context),
            icon: const Icon(TmsIcons.arrowForward, size: 16),
            label: Text(context.tr('teams.detail.open_dashboard')),
          ),
        ),
      ],
    );
  }
}

class TeamFilesTab extends ConsumerWidget {
  const TeamFilesTab({super.key, required this.teamId});
  final String teamId;

  Future<void> _open(BuildContext context, WidgetRef ref, String id) async {
    try {
      final task = await ref.read(tasksRepositoryProvider).byId(id);
      if (!context.mounted) return;
      ref.read(openedTaskProvider.notifier).open(task);
      TmsRoute.task.open(context);
    } catch (error) {
      if (context.mounted) {
        designToast(context, taskErrorMessage(context, error));
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final day = DateFormat.MMMd(context.locale.toString());
    return _list(
      context,
      ref.watch(teamFilesProvider(teamId)),
      context.tr('teams.detail.no_files'),
      () => ref.invalidate(teamFilesProvider(teamId)),
      (TeamFile f) => DesignCard(
        padding: EdgeInsets.zero,
        child: DesignTile(
          icon: TmsIcons.file,
          color: DesignColor.blue,
          title: f.name,
          subtitle: '${f.uploader} · ${day.format(f.at)}',
          onTap: f.taskId == null ? null : () => _open(context, ref, f.taskId!),
        ),
      ),
    );
  }
}
