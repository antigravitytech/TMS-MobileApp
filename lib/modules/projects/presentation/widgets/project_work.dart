part of '../project_detail_screen.dart';

enum _WorkFilter { all, today, upcoming, waiting, done }

Color _taskColor(PlanTaskState s) => switch (s) {
  PlanTaskState.todo => DesignColor.teal,
  PlanTaskState.doing => DesignColor.blue,
  PlanTaskState.blocked => DesignColor.red,
  PlanTaskState.done => DesignColor.green,
  PlanTaskState.cancelled => DesignColor.amber,
};

class _Work extends StatefulWidget {
  const _Work({required this.project, required this.onOpen});
  final ProjectDetail project;
  final ValueChanged<PlanTask> onOpen;
  @override
  State<_Work> createState() => _WorkState();
}

class _WorkState extends State<_Work> {
  var _filter = _WorkFilter.all;

  bool _matches(PlanTask t, DateTime today) => switch (_filter) {
    _WorkFilter.all => true,
    _WorkFilter.today =>
      t.open && !t.start.isAfter(today) && !t.end.isBefore(today),
    _WorkFilter.upcoming => t.open && t.start.isAfter(today),
    _WorkFilter.waiting => t.state == PlanTaskState.blocked,
    _WorkFilter.done => t.state == PlanTaskState.done,
  };

  @override
  Widget build(BuildContext context) {
    final p = widget.project;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final shown = p.tasks.where((t) => _matches(t, today)).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        TmsChipRow(
          padding: 0,
          children: [
            for (final f in _WorkFilter.values)
              TmsChip(
                label: context.tr('project.work.${f.name}'),
                selected: _filter == f,
                onTap: () => setState(() => _filter = f),
              ),
          ],
        ),
        if (shown.isEmpty)
          DesignEmpty(
            context.tr('common.nothing_here'),
            context.tr('project.work.empty'),
          ),
        for (final d in p.deliverables)
          if (shown.any((t) => t.deliverable == d.id)) ...[
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                d.name.toUpperCase(),
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1,
                  color: context.muted,
                ),
              ),
            ),
            DesignSection(
              children: [
                for (final t in shown.where((t) => t.deliverable == d.id))
                  DesignTile(
                    leading: DesignAvatar(
                      kitPerson(p.nameOf(t.owner)).$1,
                      color: kitPerson(p.nameOf(t.owner)).$2,
                      size: 34,
                    ),
                    title: t.title,
                    subtitle:
                        '${p.nameOf(t.owner)} · ${projectDay(context, t.end)}',
                    trailing: Text(
                      context.tr('project.work.${t.state.name}'),
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: _taskColor(t.state),
                      ),
                    ),
                    onTap: () => widget.onOpen(t),
                  ),
              ],
            ),
          ],
      ],
    );
  }
}

/// Milestones and task due dates, soonest first.
class _Dates extends StatelessWidget {
  const _Dates({required this.project});
  final ProjectDetail project;
  @override
  Widget build(BuildContext context) {
    final p = project;
    final rows = <(DateTime, bool, String, String)>[
      for (final m in p.milestones)
        if (m.date case final date?) (date, true, m.name, ''),
      for (final t in p.tasks)
        if (t.state != PlanTaskState.cancelled)
          (t.end, false, t.title, p.nameOf(t.owner)),
    ]..sort((a, b) => a.$1.compareTo(b.$1));
    if (rows.isEmpty) {
      return DesignEmpty(
        context.tr('common.nothing_here'),
        context.tr('project.dates_empty'),
        icon: TmsIcons.calendar,
      );
    }
    final month = DateFormat('MMMM y', context.locale.toString());
    final day = DateFormat('EEE d', context.locale.toString());
    final today = DateUtils.dateOnly(DateTime.now());
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 8,
      children: [
        for (final (i, (date, milestone, title, who)) in rows.indexed) ...[
          if (i == 0 || rows[i - 1].$1.month != date.month)
            Padding(
              padding: EdgeInsets.only(top: i == 0 ? 0 : 10),
              child: Text(
                month.format(date),
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          DesignCard(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
            color: milestone
                ? Color.alphaBlend(
                    DesignColor.purple.withValues(alpha: .1),
                    context.panel,
                  )
                : null,
            child: Row(
              spacing: 12,
              children: [
                SizedBox(
                  width: 52,
                  child: Text(
                    day.format(date),
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: date.isBefore(today)
                          ? context.muted
                          : context.lavender,
                    ),
                  ),
                ),
                Icon(
                  milestone ? TmsIcons.flag : TmsIcons.checkSquare,
                  size: 17,
                  color: milestone ? DesignColor.purple : context.muted,
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: TextStyle(
                          fontWeight: milestone
                              ? FontWeight.w700
                              : FontWeight.w500,
                        ),
                      ),
                      if (who.isNotEmpty) DesignLabel(who),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

/// Evidence attached to deliverables.
class _Files extends StatelessWidget {
  const _Files({required this.project});
  final ProjectDetail project;
  @override
  Widget build(BuildContext context) {
    final files = [
      for (final d in project.deliverables)
        for (final e in d.evidence) (e, d),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        DesignTitle(context.tr('project.files_title')),
        if (files.isEmpty)
          DesignLabel(context.tr('project.files_empty'))
        else
          DesignSection(
            children: [
              for (final (e, d) in files)
                DesignTile(
                  icon: TmsIcons.file,
                  color: DesignColor.blue,
                  title: e.text,
                  subtitle: '${d.name} · ${projectDay(context, e.at)}',
                  onTap: () => showDeliverableSheet(context, project.id, d.id),
                ),
            ],
          ),
        DesignButton(
          context.tr('project.open_files'),
          icon: TmsIcons.folder,
          secondary: true,
          onPressed: () => TmsRoute.files.open(context),
        ),
      ],
    );
  }
}
