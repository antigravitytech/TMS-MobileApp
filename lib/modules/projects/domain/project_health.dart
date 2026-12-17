import 'plan_schedule.dart';
import 'project_money.dart';
import 'project_plan.dart';
import 'work_calendar.dart';

/// One part of the health. [na] is a part that can't be judged yet.
enum HealthLevel { green, amber, red, na }

enum OverallHealth {
  green,
  amber,
  red,
  notAssessed,
  needsUpdate,

  /// Closed with every required deliverable accepted.
  complete,

  /// Closed with work still open.
  closed;

  static OverallHealth parse(String code) => switch (code) {
    'green' => green,
    'red' => red,
    _ => amber,
  };
}

/// Why the health is what it is: a translation key under
/// `project.reason.` and the facts in it. Dates, money and states are kept
/// as values for the screen to word.
typedef HealthReason = ({String key, Map<String, Object> facts});

HealthReason reason(String key, [Map<String, Object> facts = const {}]) =>
    (key: key, facts: facts);

class PlanHealth {
  const PlanHealth({
    required this.overall,
    OverallHealth? computed,
    this.schedule = HealthLevel.na,
    this.cost = HealthLevel.na,
    this.quality = HealthLevel.na,
    this.scheduleReasons = const [],
    this.costReasons = const [],
    this.qualityReasons = const [],
    this.missing = const [],
    this.note,
  }) : computed = computed ?? overall;

  final OverallHealth overall;

  /// What the rules say, before a manager's own judgement.
  final OverallHealth computed;
  final HealthLevel schedule, cost, quality;
  final List<HealthReason> scheduleReasons, costReasons, qualityReasons;

  /// What would make the health more certain.
  final List<HealthReason> missing;

  /// Said instead of the parts when there is nothing to judge.
  final HealthReason? note;

  bool get overridden => overall != computed;
}

/// The health of [p] by rules anyone can check: the worst part wins.
PlanHealth planHealth(ProjectPlan p, PlanSchedule schedule, {DateTime? asOf}) {
  final now = asOf ?? today();
  if (p.closed) {
    final open = p.deliverables
        .where((d) => d.required && !d.cancelled && !d.accepted)
        .length;
    final on = p.closedAt ?? now;
    return open > 0 || (p.closeout?.exception ?? '').isNotEmpty
        ? PlanHealth(
            overall: OverallHealth.closed,
            note: reason('closedOpen', {'date': on, 'count': open}),
          )
        : PlanHealth(
            overall: OverallHealth.complete,
            note: reason('closedOn', {'date': on}),
          );
  }
  if (p.draft || p.tasks.isEmpty || !p.milestones.any((m) => m.date != null)) {
    return PlanHealth(
      overall: OverallHealth.notAssessed,
      note: reason('planNeedsDates'),
      missing: [
        reason(p.tasks.isEmpty ? 'noWorkPlanned' : 'milestonesNeedDates'),
      ],
    );
  }
  final last = parseDay(p.activity.firstOrNull?.at) ?? p.start;
  if (workDiff(last, now) > (p.reviewDays > 0 ? p.reviewDays : 7)) {
    return PlanHealth(
      overall: OverallHealth.needsUpdate,
      note: reason('noUpdateSince', {'date': last}),
    );
  }
  final (dates, why) = _schedulePart(p, schedule, now);
  final m = money(p);
  final over = m.budget == null ? null : (m.forecast - m.budget!) / m.budget!;
  final cost = switch (over) {
    null => HealthLevel.na,
    > .1 => HealthLevel.red,
    > 0 => HealthLevel.amber,
    _ => HealthLevel.green,
  };
  final blocked = [
    for (final t in p.tasks)
      if (t.state == PlanTaskState.blocked) t,
  ];
  final returned = [
    for (final d in p.deliverables)
      if (d.state == DeliverableState.returned) d,
  ];
  final stopsRelease = [
    for (final t in blocked)
      if (t.blocker?.releaseBlocking ?? false) t,
  ];
  final quality = stopsRelease.isNotEmpty
      ? HealthLevel.red
      : blocked.isNotEmpty || returned.isNotEmpty
      ? HealthLevel.amber
      : HealthLevel.green;
  final computed = switch (worst([dates, cost, quality])) {
    HealthLevel.red => OverallHealth.red,
    HealthLevel.amber => OverallHealth.amber,
    _ => OverallHealth.green,
  };
  final own = p.override;
  return PlanHealth(
    overall: own != null && !own.expires.isBefore(now)
        ? OverallHealth.parse(own.status)
        : computed,
    computed: computed,
    schedule: dates,
    cost: cost,
    quality: quality,
    scheduleReasons: [why],
    costReasons: [
      if (over == null)
        reason('noBudget')
      else
        reason(over > 0 ? 'overBudget' : 'withinBudget', {
          'forecast': m.forecast,
          'budget': m.budget!,
          'pct': over > 0
              ? (over * 100).toStringAsFixed(1)
              : '${(m.exposure! * 100).round()}',
        }),
    ],
    qualityReasons: [
      for (final t in stopsRelease)
        reason('releaseBlocker', {
          'name': t.title,
          'reason': t.blocker?.reason ?? '',
        }),
      for (final t in blocked)
        if (!stopsRelease.contains(t))
          reason('blocked', {
            'name': t.title,
            'reason': t.blocker?.reason ?? '',
          }),
      for (final d in returned)
        reason('returned', {'name': d.name, 'reason': d.returnReason}),
      if (blocked.isEmpty && returned.isEmpty) reason('noBlockers'),
    ],
    missing: [
      if (schedule.ok && p.baseline == null && !p.simple) reason('noBaseline'),
    ],
  );
}

HealthLevel worst(Iterable<HealthLevel> levels) =>
    levels.contains(HealthLevel.red)
    ? HealthLevel.red
    : levels.contains(HealthLevel.amber)
    ? HealthLevel.amber
    : HealthLevel.green;

/// Amber up to five working days late, red after that, or as soon as a
/// mandatory milestone's date passes.
(HealthLevel, HealthReason) _schedulePart(
  ProjectPlan p,
  PlanSchedule schedule,
  DateTime now,
) {
  if (!schedule.ok) {
    return (
      HealthLevel.red,
      reason(schedule.unsupported ? 'unsupported' : 'circular'),
    );
  }
  final base = p.baseline;
  var late = 0;
  HealthReason? why;
  for (final m in p.milestones) {
    if (p.milestoneDone(m)) continue;
    final ref = p.milestoneReference(m);
    final at = p.milestoneForecast(m, schedule);
    if (ref == null || at == null) continue;
    final missed = m.mandatory && now.isAfter(ref);
    final days = missed ? 99 : workDiff(ref, at);
    if (days <= late) continue;
    late = days;
    why = missed
        ? reason('mandatoryPassed', {'name': m.name, 'date': ref})
        : reason(base == null ? 'milestoneLate' : 'milestoneLateBaseline', {
            'name': m.name,
            'forecast': at,
            'date': ref,
            'count': days,
            'version': base?.version ?? 0,
          });
  }
  for (final d in p.deliverables) {
    final days = p.deliverableSlip(d, schedule, asOf: now);
    if (days <= late) continue;
    late = days;
    final at = p.deliverableForecast(d, schedule) ?? now;
    why = reason('deliverableLate', {
      'name': d.name,
      // Once overdue it can't finish before today, which the days count to.
      'forecast': d.due!.isBefore(now) ? laterOf(at, now) : at,
      'date': d.due!,
      'count': days,
    });
  }
  return (
    late > 5
        ? HealthLevel.red
        : late > 0
        ? HealthLevel.amber
        : HealthLevel.green,
    why ??
        (base == null
            ? reason('onCommitted')
            : reason('onBaseline', {'version': base.version})),
  );
}

typedef DeliveryProgress = ({double? share, int accepted, int total});

/// Accepted delivery: required deliverables, by weight. Never the same
/// number as tasks done.
DeliveryProgress deliveryProgress(ProjectPlan p) {
  double weight(Deliverable d) => d.weight == 0 ? 1 : d.weight;
  final counted = [
    for (final d in p.deliverables)
      if (d.required && !d.cancelled) d,
  ];
  final total = counted.fold<double>(0, (sum, d) => sum + weight(d));
  final done = counted.where((d) => d.accepted);
  return (
    share: total == 0
        ? null
        : done.fold<double>(0, (sum, d) => sum + weight(d)) / total,
    accepted: done.length,
    total: counted.length,
  );
}

typedef TaskProgress = ({double? share, int done, int total, int cancelled});

/// Tasks done. A task split into parts is counted by its parts.
TaskProgress taskProgress(ProjectPlan p) {
  final parents = {for (final t in p.tasks) ?t.parent};
  final leaves = p.tasks.where((t) => !parents.contains(t.id)).toList();
  final counted = leaves.where((t) => t.state != PlanTaskState.cancelled);
  final done = counted.where((t) => t.state == PlanTaskState.done).length;
  return (
    share: counted.isEmpty ? null : done / counted.length,
    done: done,
    total: counted.length,
    cancelled: leaves.length - counted.length,
  );
}

/// What still stands in the way of closing the project.
List<HealthReason> closeReadiness(ProjectPlan p) => [
  for (final d in p.deliverables)
    if (d.required && !d.cancelled && !d.accepted)
      reason('notAccepted', {'name': d.name, 'state': d.state}),
  for (final g in p.gates)
    if (g.mandatory && g.status != GateStatus.approved)
      reason('gateOpen', {'name': g.name, 'state': g.status}),
  for (final t in p.tasks)
    if (t.state == PlanTaskState.blocked)
      reason('taskBlocked', {'name': t.title}),
  for (final c in p.changes)
    if (c.status == ChangeStatus.pending)
      reason('changeUndecided', {'name': c.title}),
];

enum ControlKind { gate, baseline, costBaseline, dependencies }

typedef ActiveControl = ({ControlKind kind, String name, String from});

/// Controls from a more detailed mode that still apply after the plan was
/// made simpler, with the least mode that shows them.
List<ActiveControl> activeControls(ProjectPlan p) {
  if (!p.activity.any((a) => a.text.startsWith('Mode changed'))) {
    return const [];
  }
  final links = p.tasks.fold(0, (sum, t) => sum + t.deps.length);
  return [
    for (final g in p.gates)
      if (g.status != GateStatus.approved)
        (kind: ControlKind.gate, name: g.name, from: 'Advanced'),
    if (p.baseline case final b?)
      (
        kind: ControlKind.baseline,
        name: 'v${b.version} · ${isoDay(b.at)}',
        from: 'Intermediate',
      ),
    if (p.costBaseline case final c?)
      (kind: ControlKind.costBaseline, name: '${c.bac}', from: 'Advanced'),
    if (links > 0)
      (kind: ControlKind.dependencies, name: '$links', from: 'Intermediate'),
  ].where((c) => modeLevel(c.from) > modeLevel(p.mode)).toList();
}
