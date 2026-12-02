part of '../project_detail_screen.dart';

Color _loadColor(BuildContext context, double share) => share > 1
    ? DesignColor.red
    : share >= .8
    ? DesignColor.amber
    : share > 0
    ? DesignColor.green
    : context.raised;

class _People extends ConsumerWidget {
  const _People({required this.project});
  final ProjectDetail project;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = project;
    final now = DateTime.now();
    final load = workload(p, now);
    final conflicts = capacityConflicts(p, now);
    final start = weekOf(now);
    final week = DateFormat('d MMM', context.locale.toString());
    final people = {...p.people.keys, ...load.keys}.toList()
      ..sort((a, b) => p.nameOf(a).compareTo(p.nameOf(b)));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        DesignTitle(context.tr('project.ctl.workload')),
        DesignLabel(context.tr('project.ctl.workload_hint')),
        DesignCard(
          padding: const EdgeInsets.all(12),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Table(
              defaultColumnWidth: const FixedColumnWidth(56),
              columnWidths: const {0: FixedColumnWidth(110)},
              defaultVerticalAlignment: TableCellVerticalAlignment.middle,
              children: [
                TableRow(
                  children: [
                    const SizedBox(),
                    for (var w = 0; w < 6; w++)
                      Text(
                        week.format(start.add(Duration(days: 7 * w))),
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 11, color: context.muted),
                      ),
                  ],
                ),
                for (final person in people)
                  TableRow(
                    children: [
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Row(
                          spacing: 8,
                          children: [
                            DesignAvatar(
                              kitPerson(p.nameOf(person)).$1,
                              color: kitPerson(p.nameOf(person)).$2,
                              size: 26,
                            ),
                            Expanded(
                              child: Text(
                                p.nameOf(person).split(' ').first,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      for (var w = 0; w < 6; w++)
                        Builder(
                          builder: (context) {
                            final share = load[person]?[w] ?? 0;
                            final color = _loadColor(context, share);
                            return Container(
                              margin: const EdgeInsets.all(3),
                              height: 30,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: share == 0
                                    ? color
                                    : color.withValues(alpha: .25),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                '${(share * 100).round()}%',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: share == 0 ? context.muted : color,
                                ),
                              ),
                            );
                          },
                        ),
                    ],
                  ),
              ],
            ),
          ),
        ),
        DesignLabel(context.tr('project.ctl.workload_legend')),
        DesignTitle(context.tr('project.ctl.conflicts')),
        if (conflicts.isEmpty)
          DesignLabel(context.tr('project.ctl.no_conflicts'))
        else
          for (final c in conflicts)
            DesignCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 8,
                children: [
                  Text(
                    context.tr(
                      'project.ctl.conflict',
                      namedArgs: {
                        'name': p.nameOf(c.person).split(' ').first,
                        'pct': '${(c.share * 100).round()}',
                        'date': week.format(c.week),
                      },
                    ),
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  DesignLabel(
                    c.room.isEmpty
                        ? context.tr('project.ctl.no_room')
                        : context.tr(
                            'project.ctl.has_room',
                            namedArgs: {
                              'list': [
                                for (final (who, share) in c.room)
                                  '${p.nameOf(who).split(' ').first} (${(share * 100).round()}%)',
                              ].join(', '),
                            },
                          ),
                  ),
                  if (p.canManage)
                    Align(
                      alignment: Alignment.centerLeft,
                      child: KitMiniButton(
                        context.tr('project.ctl.swap'),
                        onPressed: () => saveProjectChange(
                          context,
                          ref,
                          p,
                          (q, now) => q.copyWith(
                            activity: [
                              ...q.activity,
                              (
                                at: now,
                                who: q.me,
                                text:
                                    'Swap requested for ${q.nameOf(c.person)} in the week of ${week.format(c.week)}',
                              ),
                            ],
                          ),
                          context.tr('project.ctl.swap_sent'),
                        ),
                      ),
                    ),
                ],
              ),
            ),
        DesignTitle(context.tr('project.ctl.members')),
        DesignSection(
          children: [
            for (final person in people)
              DesignTile(
                leading: DesignAvatar(
                  kitPerson(p.nameOf(person)).$1,
                  color: kitPerson(p.nameOf(person)).$2,
                  size: 36,
                ),
                title: p.nameOf(person),
                subtitle: context.plural(
                  'project.ctl.tasks_open',
                  p.tasks.where((t) => t.owner == person && t.open).length,
                ),
              ),
          ],
        ),
      ],
    );
  }
}
