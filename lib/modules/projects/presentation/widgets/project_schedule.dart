part of '../project_detail_screen.dart';

const _slips = [1, 2, 3, 5, 10];

class _Schedule extends ConsumerStatefulWidget {
  const _Schedule({required this.project});
  final ProjectDetail project;
  @override
  ConsumerState<_Schedule> createState() => _ScheduleState();
}

class _ScheduleState extends ConsumerState<_Schedule> {
  var _compare = false;
  String? _ripple;
  var _slip = 3;

  @override
  Widget build(BuildContext context) {
    final p = widget.project;
    final baseline = p.controls.baselines.lastOrNull;
    final critical = criticalTasks(p);
    final dates = [
      for (final t in p.tasks) ...[t.start, t.end],
      for (final m in p.milestones) ?m.date,
      if (_compare && baseline != null)
        for (final (s, e) in baseline.tasks.values) ...[s, e],
    ];
    if (dates.isEmpty) {
      return DesignEmpty(
        context.tr('common.nothing_here'),
        context.tr('project.dates_empty'),
      );
    }
    final from = dates.reduce((a, b) => a.isBefore(b) ? a : b);
    final to = dates.reduce((a, b) => a.isAfter(b) ? a : b);
    final span = to.difference(from).inDays + 1;
    final next = (baseline?.version ?? 0) + 1;
    final moved = _ripple == null ? null : ripple(p.tasks, _ripple!, _slip);
    final day = DateFormat('d MMM', context.locale.toString());
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        DesignTitle(context.tr('project.ctl.schedule')),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            if (p.canManage && !p.closed)
              KitMiniButton(
                context.tr(
                  'project.ctl.approve_baseline',
                  namedArgs: {'n': '$next'},
                ),
                primary: true,
                onPressed: () => saveProjectChange(
                  context,
                  ref,
                  p,
                  (q, now) => q.approveBaseline(now),
                  context.tr(
                    'project.ctl.baseline_approved',
                    namedArgs: {'n': '$next'},
                  ),
                ),
              ),
            if (baseline != null)
              TmsChip(
                label: context.tr(
                  'project.ctl.compare',
                  namedArgs: {'n': '${baseline.version}'},
                ),
                compact: true,
                selected: _compare,
                onTap: () => setState(() => _compare = !_compare),
              ),
          ],
        ),
        DesignCard(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const SizedBox(width: 118),
                  Expanded(
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        for (final d in [from, to])
                          Text(
                            day.format(d),
                            style: TextStyle(
                              fontSize: 11,
                              color: context.muted,
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
              for (final d in p.deliverables)
                if (p.tasks.any((t) => t.deliverable == d.id)) ...[
                  Padding(
                    padding: const EdgeInsets.only(top: 10, bottom: 4),
                    child: Text(
                      d.name,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  for (final t in p.tasks.where((t) => t.deliverable == d.id))
                    _Bar(
                      task: t,
                      from: from,
                      span: span,
                      critical: critical.contains(t.id),
                      planned: _compare ? baseline?.tasks[t.id] : null,
                    ),
                ],
              const SizedBox(height: 8),
              DesignLabel(context.tr('project.ctl.legend')),
            ],
          ),
        ),
        DesignSection(
          children: [
            for (final m in p.milestones)
              DesignTile(
                leading: const Icon(
                  TmsIcons.flag,
                  color: DesignColor.purple,
                  size: 20,
                ),
                title: m.name,
                subtitle: [
                  if (m.date case final c?) '◇ ${day.format(c)}',
                  if (milestoneForecast(p, m) case final f?)
                    '◆ ${day.format(f)}',
                ].join('   '),
              ),
          ],
        ),
        DesignTitle(context.tr('project.ctl.ripple')),
        DesignLabel(context.tr('project.ctl.ripple_hint')),
        TmsChipRow(
          padding: 0,
          children: [
            for (final t in p.tasks.where((t) => t.open))
              TmsChip(
                label: t.title,
                compact: true,
                selected: _ripple == t.id,
                onTap: () => setState(() => _ripple = t.id),
              ),
          ],
        ),
        TmsChipRow(
          padding: 0,
          children: [
            for (final n in _slips)
              TmsChip(
                label: context.plural('project.ctl.slip', n),
                compact: true,
                selected: _slip == n,
                onTap: () => setState(() => _slip = n),
              ),
          ],
        ),
        if (moved == null)
          DesignLabel(context.tr('project.ctl.ripple_pick'))
        else
          Builder(
            builder: (context) {
              final lines = [
                for (final (i, t) in moved.indexed)
                  if (t.end != p.tasks[i].end)
                    context.tr(
                      'project.ctl.moves',
                      namedArgs: {'task': t.title, 'date': day.format(t.end)},
                    ),
              ];
              return DesignCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 6,
                  children: [
                    for (final l
                        in lines.isEmpty
                            ? [context.tr('project.ctl.nothing_moves')]
                            : lines)
                      DesignLabel(l),
                  ],
                ),
              );
            },
          ),
        DesignTitle(context.tr('project.ctl.deps')),
        if (!p.tasks.any((t) => t.deps.isNotEmpty))
          DesignLabel(context.tr('project.ctl.no_deps'))
        else
          DesignSection(
            children: [
              for (final t in p.tasks)
                for (final dep in t.deps)
                  if (p.tasks.where((x) => x.id == dep).firstOrNull
                      case final before?)
                    DesignTile(
                      icon: TmsIcons.link,
                      title: context.tr(
                        'project.ctl.must_finish',
                        namedArgs: {'before': before.title, 'after': t.title},
                      ),
                    ),
            ],
          ),
      ],
    );
  }
}

/// One task's bar on the timeline, with its baseline under it.
class _Bar extends StatelessWidget {
  const _Bar({
    required this.task,
    required this.from,
    required this.span,
    required this.critical,
    this.planned,
  });
  final PlanTask task;
  final DateTime from;
  final int span;
  final bool critical;
  final (DateTime, DateTime)? planned;

  @override
  Widget build(BuildContext context) {
    final t = task;
    final color = _taskColor(t.state);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          SizedBox(
            width: 118,
            child: Text(
              t.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12, color: context.muted),
            ),
          ),
          Expanded(
            child: LayoutBuilder(
              builder: (context, box) {
                double x(DateTime d) =>
                    box.maxWidth * d.difference(from).inDays / span;
                double w(DateTime s, DateTime e) =>
                    (box.maxWidth * (e.difference(s).inDays + 1) / span).clamp(
                      4,
                      box.maxWidth,
                    );
                return SizedBox(
                  height: planned == null ? 18 : 24,
                  child: Stack(
                    children: [
                      if (planned case (final s, final e))
                        Positioned(
                          left: x(s),
                          top: 18,
                          width: w(s, e),
                          height: 4,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: context.muted.withValues(alpha: .5),
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                        ),
                      Positioned(
                        left: x(t.start),
                        top: 0,
                        width: w(t.start, t.end),
                        height: 16,
                        child: Container(
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: color.withValues(alpha: .35),
                            border: Border.all(
                              color: critical ? DesignColor.red : color,
                              width: critical ? 1.6 : 1,
                            ),
                            borderRadius: BorderRadius.circular(5),
                          ),
                          child: Text(
                            '${t.duration}d',
                            maxLines: 1,
                            style: const TextStyle(
                              fontSize: 9.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
