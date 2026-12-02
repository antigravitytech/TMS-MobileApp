part of '../project_detail_screen.dart';

/// Three ways to recover the latest milestone, compared in a sandbox.
class _Rescue extends ConsumerWidget {
  const _Rescue({required this.project});
  final ProjectDetail project;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = project;
    String t(String key) => context.tr('project.ctl.$key');
    final day = DateFormat('d MMM', context.locale.toString());
    final late = healthCheck(p).lateMilestone;
    if (late == null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 8,
        children: [DesignTitle(t('rescue')), DesignLabel(t('rescue_none'))],
      );
    }
    final options = rescueOptions(p);
    String name(RescueOption o) =>
        context.tr('project.ctl.option.${o.kind.name}');
    final costText = [
      for (final o in options)
        o.cost == 0
            ? '—'
            : '${o.cost > 0 ? '+' : '−'}${naira(context, o.cost.abs())}',
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 10,
      children: [
        DesignTitle(t('rescue')),
        DesignLabel(t('rescue_hint')),
        Text(
          context.tr(
            'project.ctl.rescue_intro',
            namedArgs: {
              'name': late.name,
              'forecast': projectDay(context, milestoneForecast(p, late)!),
              'date': projectDay(context, late.date!),
            },
          ),
          style: const TextStyle(height: 1.4),
        ),
        DesignCard(
          padding: const EdgeInsets.all(12),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Table(
              defaultColumnWidth: const FixedColumnWidth(96),
              columnWidths: const {0: FixedColumnWidth(120)},
              children: [
                TableRow(
                  children: [
                    const SizedBox(),
                    for (final o in options)
                      Text(
                        name(o),
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                  ],
                ),
                for (final m in p.milestones)
                  TableRow(
                    children: [
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Text(
                          m.name,
                          style: TextStyle(
                            fontSize: 12.5,
                            color: context.muted,
                          ),
                        ),
                      ),
                      for (final o in options)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          child: Text(
                            o.forecasts[m.id] == null
                                ? '—'
                                : day.format(o.forecasts[m.id]!),
                            style: const TextStyle(fontSize: 12.5),
                          ),
                        ),
                    ],
                  ),
                TableRow(
                  children: [
                    Text(
                      t('finish'),
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    for (final o in options)
                      Text(
                        o.finish == null ? '—' : day.format(o.finish!),
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                  ],
                ),
                TableRow(
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(
                        t('cost_change'),
                        style: TextStyle(color: context.muted),
                      ),
                    ),
                    for (final c in costText)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(c),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
        if (options[1].subject.isNotEmpty)
          DesignLabel(
            context.tr(
              'project.ctl.capacity_note',
              namedArgs: {'task': options[1].subject},
            ),
          ),
        if (options[2].subject.isNotEmpty)
          DesignLabel(
            context.tr(
              'project.ctl.scope_note',
              namedArgs: {'name': options[2].subject},
            ),
          ),
        if (p.canManage && !p.closed) ...[
          for (final o in options.skip(1))
            if (o.subject.isNotEmpty)
              DesignButton(
                context.tr('project.ctl.commit', namedArgs: {'name': name(o)}),
                secondary: o.kind == RescueKind.scope,
                onPressed: () => saveProjectChange(
                  context,
                  ref,
                  p,
                  (q, now) => q.commitRescue(o, now),
                  context.tr(
                    'project.ctl.committed',
                    namedArgs: {'name': name(o)},
                  ),
                ),
              ),
          DesignLabel(t('commit_note')),
        ],
      ],
    );
  }
}
