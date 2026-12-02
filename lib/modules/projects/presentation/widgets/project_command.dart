part of '../project_detail_screen.dart';

/// Asks to approve or decline [d], and records the answer.
Future<void> _decide(
  BuildContext context,
  WidgetRef ref,
  ProjectDetail p,
  ProjectDecision d,
) async {
  final approve = await designSheet<bool>(
    context,
    title: d.title,
    builder: (sheet) => Row(
      spacing: 10,
      children: [
        Expanded(
          child: DesignButton(
            context.tr('project.ctl.approve'),
            onPressed: () => Navigator.pop(sheet, true),
          ),
        ),
        Expanded(
          child: DesignButton(
            context.tr('project.ctl.decline'),
            secondary: true,
            onPressed: () => Navigator.pop(sheet, false),
          ),
        ),
      ],
    ),
  );
  if (approve == null || !context.mounted) return;
  await saveProjectChange(
    context,
    ref,
    p,
    (q, now) => q.decide(d, approve, now),
    context.tr('project.ctl.decided'),
  );
}

class _Command extends ConsumerWidget {
  const _Command({required this.project, required this.onTab});
  final ProjectDetail project;
  final ValueChanged<_Tab> onTab;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = project;
    final now = DateTime.now();
    final list = exceptions(p, now);
    final m = money(p);
    final critical = criticalTasks(p);
    final threatened = {
      for (final ms in p.milestones)
        if (milestoneLate(p, ms) > 0) ...ms.deliverables,
    };
    String t(String key) => context.tr('project.ctl.$key');
    String day(DateTime d) => projectDay(context, d);
    final pending = p.controls.decisions.where((d) => !d.decided);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 10,
      children: [
        Row(
          children: [
            Expanded(child: DesignTitle(t('attention'))),
            Text(
              context.plural('project.ctl.exceptions', list.length),
              style: TextStyle(color: context.muted),
            ),
          ],
        ),
        if (list.isEmpty) DesignLabel(t('no_exceptions')),
        for (final e in list)
          Builder(
            builder: (context) {
              final ms = e.kind == ExceptionKind.milestone
                  ? p.milestones.firstWhere((x) => x.id == e.detail)
                  : null;
              final (title, body, action, tab) = switch (e.kind) {
                ExceptionKind.milestone => (
                  context.tr(
                    'project.ctl.threat',
                    namedArgs: {'name': e.title},
                  ),
                  context.tr(
                    'project.ctl.threat_body',
                    namedArgs: {
                      'forecast': day(milestoneForecast(p, ms!)!),
                      'date': day(ms.date!),
                      'days': '${milestoneLate(p, ms)}',
                    },
                  ),
                  t('open_rescue'),
                  _Tab.analytics,
                ),
                ExceptionKind.budget => (
                  context.tr(
                    'project.ctl.budget_exception',
                    namedArgs: {'pct': '${(m.exposure * 100).round()}'},
                  ),
                  context.tr(
                    'project.ctl.budget_exception_body',
                    namedArgs: {
                      'forecast': naira(context, m.forecast),
                      'budget': naira(context, m.budget),
                    },
                  ),
                  t('see_money'),
                  _Tab.commercials,
                ),
                ExceptionKind.capacity => (
                  context.tr(
                    'project.ctl.capacity_exception',
                    namedArgs: {
                      'name': e.title.split(' ').first,
                      'date': DateFormat(
                        'd MMM',
                        context.locale.toString(),
                      ).format(DateTime.parse(e.detail)),
                    },
                  ),
                  '',
                  t('see_workload'),
                  _Tab.resources,
                ),
                ExceptionKind.gate => (
                  context.tr(
                    'project.ctl.gate_exception',
                    namedArgs: {'name': e.title},
                  ),
                  '',
                  t('see_governance'),
                  _Tab.governance,
                ),
                ExceptionKind.blocked => (
                  context.tr(
                    'project.ctl.blocked_exception',
                    namedArgs: {'name': e.title},
                  ),
                  e.detail,
                  t('see_workload'),
                  _Tab.delivery,
                ),
              };
              return DesignCard(
                color: Color.alphaBlend(
                  DesignColor.red.withValues(alpha: .08),
                  context.panel,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 6,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    if (body.isNotEmpty) DesignLabel(body),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: KitMiniButton(action, onPressed: () => onTab(tab)),
                    ),
                  ],
                ),
              );
            },
          ),
        if (pending.isNotEmpty) DesignTitle(t('clock')),
        for (final d in pending)
          Builder(
            builder: (context) {
              final (waited, left) = decisionClock(d, now);
              final affects = [
                for (final id in d.affects)
                  ?p.milestones.where((x) => x.id == id).firstOrNull?.name,
              ];
              return DesignCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 8,
                  children: [
                    Text(
                      d.title,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Row(
                      children: [
                        Expanded(
                          child: _ClockFigure(
                            '$waited',
                            context.plural('project.ctl.waiting', waited),
                            DesignColor.amber,
                          ),
                        ),
                        if (left != null)
                          Expanded(
                            child: left < 0
                                ? _ClockFigure(
                                    '!',
                                    context.tr(
                                      'project.ctl.overdue_need',
                                      namedArgs: {'date': day(d.requiredBy!)},
                                    ),
                                    DesignColor.red,
                                  )
                                : _ClockFigure(
                                    '$left',
                                    context.plural(
                                      'project.ctl.until',
                                      left,
                                      namedArgs: {'date': day(d.requiredBy!)},
                                    ),
                                    left <= 2
                                        ? DesignColor.red
                                        : DesignColor.blue,
                                  ),
                          ),
                      ],
                    ),
                    if (affects.isNotEmpty)
                      DesignLabel(
                        context.tr(
                          'project.ctl.affects',
                          namedArgs: {'list': affects.join(', ')},
                        ),
                      ),
                    DesignLabel(t('delay_cost')),
                    if (p.canManage)
                      DesignButton(
                        t('decide'),
                        onPressed: () => _decide(context, ref, p, d),
                      ),
                  ],
                ),
              );
            },
          ),
        DesignTitle(t('map')),
        DesignLabel(t('map_hint')),
        DesignCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 10,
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
                p.outcome.isEmpty
                    ? context.tr('project.no_outcome')
                    : p.outcome,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              for (final d in p.deliverables)
                Container(
                  padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
                  decoration: BoxDecoration(
                    border: Border(
                      left: BorderSide(
                        width: 3,
                        color: threatened.contains(d.id)
                            ? DesignColor.red
                            : deliverableColor(d.state),
                      ),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 4,
                    children: [
                      Text(
                        d.name,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      DesignLabel(
                        [
                          if (threatened.contains(d.id)) t('threatened'),
                          context.tr('project.del.${d.state.code}'),
                        ].join(' · '),
                      ),
                      for (final task in p.tasks.where(
                        (x) => x.deliverable == d.id && x.open,
                      ))
                        DesignLabel(
                          '${critical.contains(task.id) ? '${t('critical')} · ' : ''}${task.title} · '
                          '${context.tr('project.ctl.ends', namedArgs: {'who': p.nameOf(task.owner).split(' ').first, 'date': day(task.end)})}',
                          color: critical.contains(task.id)
                              ? DesignColor.red
                              : null,
                        ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ClockFigure extends StatelessWidget {
  const _ClockFigure(this.value, this.label, this.color);
  final String value, label;
  final Color color;
  @override
  Widget build(BuildContext context) => Row(
    spacing: 8,
    children: [
      Text(
        value,
        style: TextStyle(
          fontSize: 26,
          fontWeight: FontWeight.w800,
          color: color,
        ),
      ),
      Expanded(child: DesignLabel(label)),
    ],
  );
}
