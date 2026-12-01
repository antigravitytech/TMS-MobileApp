part of '../project_detail_screen.dart';

List<Widget> _overview(BuildContext context, ProjectDetail p, HealthCheck h) {
  final today = DateTime.now();
  final next = nextMilestone(p);
  final accepted = acceptedCount(p), total = deliverableCount(p);
  final late = next == null ? 0 : milestoneLate(p, next);
  final attention = needsAttention(p, today);
  return [
    _Outcome(project: p),
    IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 10,
        children: [
          Expanded(
            child: _Stat(
              label: context.tr('project.accepted_delivery'),
              value: '${total == 0 ? 0 : (accepted * 100 / total).round()}%',
              note: context.tr(
                'project.delivery_note',
                namedArgs: {
                  'n': '$accepted',
                  'of': '$total',
                  'tasks': '${tasksDonePercent(p)}',
                },
              ),
            ),
          ),
          Expanded(
            child: _Stat(
              label: context.tr('project.needs_attention'),
              value: '$attention',
              color: attention > 0 ? DesignColor.amber : null,
              note: context.tr('project.needs_attention_hint'),
            ),
          ),
        ],
      ),
    ),
    _Stat(
      label: context.tr('project.next_milestone'),
      value: next?.name ?? context.tr('project.no_milestone'),
      note: next == null
          ? null
          : [
              projectDay(context, next.date!),
              if (late > 0)
                context.plural(
                  'project.forecast_late',
                  late,
                  namedArgs: {
                    'date': projectDay(context, milestoneForecast(p, next)!),
                  },
                ),
            ].join(' · '),
      color: late > 5
          ? DesignColor.red
          : late > 0
          ? DesignColor.amber
          : null,
    ),
    if (p.milestones.isNotEmpty) ...[
      DesignTitle(context.tr('project.milestones')),
      DesignSection(
        children: [
          for (final m in p.milestones)
            Builder(
              builder: (context) {
                final n = milestoneLate(p, m);
                final color = n > 5
                    ? DesignColor.red
                    : n > 0
                    ? DesignColor.amber
                    : DesignColor.green;
                return DesignTile(
                  leading: Icon(TmsIcons.flag, color: color, size: 20),
                  title: m.name,
                  subtitle: m.date == null
                      ? null
                      : projectDay(context, m.date!),
                  trailing: Text(
                    n > 0
                        ? context.tr(
                            'project.forecast',
                            namedArgs: {
                              'date': projectDay(
                                context,
                                milestoneForecast(p, m)!,
                              ),
                            },
                          )
                        : context.tr('project.on_time'),
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: color,
                    ),
                  ),
                );
              },
            ),
        ],
      ),
    ],
    _Deliverables(project: p),
    _Health(check: h, project: p),
    _Priority(project: p),
    DesignTitle(context.tr('project.activity')),
    if (p.activity.isEmpty)
      DesignLabel(context.tr('project.no_activity'))
    else
      DesignSection(
        children: [
          for (final a in p.activity.reversed.take(8))
            DesignTile(
              leading: DesignAvatar(
                kitPerson(p.nameOf(a.who)).$1,
                color: kitPerson(p.nameOf(a.who)).$2,
                size: 34,
              ),
              title: a.text,
              subtitle: '${p.nameOf(a.who)} · ${projectDay(context, a.at)}',
            ),
        ],
      ),
  ];
}

class _Outcome extends StatelessWidget {
  const _Outcome({required this.project});
  final ProjectDetail project;
  @override
  Widget build(BuildContext context) {
    final p = project;
    return DesignCard(
      onTap: p.brief.isEmpty
          ? null
          : () => designSheet<void>(
              context,
              title: context.tr('project.brief'),
              builder: (_) =>
                  Text(p.brief, style: const TextStyle(height: 1.5)),
            ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 6,
        children: [
          Text(
            context.tr('project.outcome').toUpperCase(),
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 1,
              color: context.muted,
            ),
          ),
          Text(
            p.outcome.isEmpty ? context.tr('project.no_outcome') : p.outcome,
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
          ),
          if (p.acceptOwner.isNotEmpty)
            DesignLabel(
              context.tr(
                'project.accepted_by',
                namedArgs: {'name': p.nameOf(p.acceptOwner)},
              ),
            ),
          if (p.brief.isNotEmpty)
            Text(
              context.tr('project.show_brief'),
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: context.lavender,
              ),
            ),
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({
    required this.label,
    required this.value,
    this.note,
    this.color,
  });
  final String label, value;
  final String? note;
  final Color? color;
  @override
  Widget build(BuildContext context) => DesignCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 4,
      mainAxisAlignment: .center,
      children: [
        DesignLabel(label),
        Text(
          value,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w800,
            letterSpacing: -.4,
            color: color,
          ),
        ),
        if (note != null)
          Text(note!, style: TextStyle(fontSize: 12, color: context.muted)),
      ],
    ),
  );
}

class _Health extends StatelessWidget {
  const _Health({required this.check, required this.project});
  final HealthCheck check;
  final ProjectDetail project;
  @override
  Widget build(BuildContext context) {
    final h = check;
    final late = h.lateMilestone;
    String level(HealthLevel l) => context.tr('project.health.${l.name}');
    final rows = [
      (
        'schedule',
        h.schedule,
        late == null
            ? context.tr('project.health.schedule_ok')
            : context.plural(
                'project.health.schedule_late',
                h.lateDays,
                namedArgs: {
                  'name': late.name,
                  'forecast': projectDay(
                    context,
                    milestoneForecast(project, late)!,
                  ),
                  'date': projectDay(context, late.date!),
                },
              ),
      ),
      ('cost', HealthLevel.na, context.tr('project.health.cost_na')),
      (
        'quality',
        h.quality,
        h.quality == HealthLevel.green
            ? context.tr('project.health.quality_ok')
            : context.tr(
                'project.health.quality_bad',
                namedArgs: {
                  'blocked': '${h.blocked}',
                  'returned': '${h.returned}',
                },
              ),
      ),
    ];
    return DesignCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  context.tr('project.health.title'),
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              TmsChip(
                label: level(h.overall),
                color: healthColor(context, h.overall),
                dot: true,
                compact: true,
              ),
              TextButton(
                onPressed: () => designSheet<void>(
                  context,
                  title: context.tr(
                    'project.health.why_title',
                    namedArgs: {'level': level(h.overall).toLowerCase()},
                  ),
                  builder: (_) =>
                      DesignLabel(context.tr('project.health.rule')),
                ),
                child: Text(context.tr('project.health.why')),
              ),
            ],
          ),
          for (final (key, l, why) in rows)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 10,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 5),
                  child: Icon(
                    TmsIcons.circle,
                    size: 10,
                    color: healthColor(context, l),
                  ),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 2,
                    children: [
                      Text(
                        '${context.tr('project.health.$key')} · ${level(l)}',
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      DesignLabel(why),
                    ],
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}
