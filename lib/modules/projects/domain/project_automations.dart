import 'plan_schedule.dart';
import 'project_capacity.dart';
import 'project_health.dart';
import 'project_money.dart';
import 'project_plan.dart';
import 'project_roles.dart';
import 'work_calendar.dart';

/// Every rule the server runs, with the least mode that offers it.
const projectAutomations = [
  ('AUTO-01', 'Simple'),
  ('AUTO-06', 'Simple'),
  ('AUTO-02', 'Simple'),
  ('AUTO-03', 'Simple'),
  ('AUTO-04', 'Simple'),
  ('AUTO-05', 'Simple'),
  ('AUTO-07', 'Intermediate'),
  ('AUTO-08', 'Intermediate'),
  ('AUTO-09', 'Intermediate'),
  ('AUTO-12', 'Intermediate'),
  ('AUTO-13', 'Advanced'),
  ('AUTO-14', 'Advanced'),
  ('AUTO-16', 'Advanced'),
];

/// Whether [code] runs at all, and is offered in [mode].
bool automationAllowed(String code, String mode) => projectAutomations.any(
  (a) => a.$1 == code && modeLevel(a.$2) <= modeLevel(mode),
);

/// Something a rule would do now. The server keeps each event's [key], so
/// the same one never runs twice. [to] are the people it tells.
typedef AutomationEvent = ({
  String rule,
  String key,
  List<String> to,
  Map<String, Object> facts,
});

/// What each rule would do to [p] right now, for a preview. The server is
/// the one that runs them.
List<AutomationEvent> automationEvents(
  ProjectPlan p, {
  required List<String> managers,
  List<String> finance = const [],
  List<String> sponsors = const [],
  List<NamedPlan>? plans,
  List<Leave> leave = const [],
  DateTime? asOf,
}) {
  final now = asOf ?? today();
  final out = <AutomationEvent>[];
  void add(
    String rule,
    String key,
    Iterable<String> to,
    Map<String, Object> facts,
  ) => out.add((
    rule: rule,
    key: '$rule:$key',
    to: {...to.where((id) => id.isNotEmpty)}.toList(),
    facts: facts,
  ));
  String day(DateTime? d) => d == null ? '' : isoDay(d);

  if (p.closed) {
    // Benefits are measured after the work, so this rule outlives it.
    for (final b in p.benefits) {
      if (b.due case final due? when !due.isAfter(now)) {
        add(
          'AUTO-16',
          '${b.id}:${day(due)}',
          [b.owner],
          {'name': b.name, 'date': due},
        );
      }
    }
    return out;
  }
  if (p.draft) return out;
  final schedule = PlanSchedule.of(p, asOf: now);
  final open = p.tasks.where((t) => t.open).toList();
  final soon = addWorkingDays(now, 2);
  for (final t in open) {
    final end = schedule[t.id]?.end;
    if (end == null || end.isBefore(now) || end.isAfter(soon)) continue;
    if (t.owner.isEmpty) continue;
    add(
      'AUTO-01',
      '${t.id}:${day(end)}',
      [t.owner],
      {'name': t.title, 'date': end},
    );
  }
  for (final t in open) {
    if (t.state == PlanTaskState.todo &&
        t.deps.isNotEmpty &&
        p.waitingOn(t).isEmpty) {
      add('AUTO-06', t.id, [t.owner], {'name': t.title});
    }
  }
  for (final d in p.deliverables) {
    if (d.state != DeliverableState.submitted) continue;
    final days = d.submittedAt == null ? 0 : workDiff(d.submittedAt!, now);
    final at = '${d.id}:v${d.version}:${day(d.submittedAt)}';
    final facts = {'name': d.name, 'count': days};
    if (days >= 1) {
      add('AUTO-02', at, p.stillToConfirm(d, managers), facts);
    }
    final next = managers
        .where((m) => m != d.owner && !p.confirmersOf(d, managers).contains(m))
        .firstOrNull;
    if (days >= 3 && next != null) add('AUTO-07', at, [next], facts);
  }
  for (final t in open) {
    final b = t.blocker;
    if (t.state != PlanTaskState.blocked || b == null) continue;
    final facts = {
      'name': t.title,
      'reason': b.reason,
      if (b.check != null) 'date': b.check!,
    };
    add('AUTO-03', '${t.id}:${b.reason}', [b.owner], facts);
    if (b.check != null && !b.check!.isAfter(now)) {
      add('AUTO-03', '${t.id}:${b.reason}:${day(b.check)}', [
        b.owner,
        t.owner,
      ], facts);
    }
  }
  final needed = p.deliverables.where((d) => d.required && !d.cancelled);
  if (needed.isNotEmpty && needed.every((d) => d.accepted)) {
    add(
      'AUTO-04',
      needed.map((d) => '${d.id}v${d.version}').join(','),
      managers,
      {'count': needed.length},
    );
  }
  final monday = mondayOf(now);
  if (p.start.isBefore(monday)) {
    add('AUTO-05', day(monday), managers, {'date': monday});
  }
  final m = money(p);
  if (m.exposure case final share? when share >= .8) {
    add(
      'AUTO-08',
      '${share > 1 ? 100 : 80}:${_plain(m.budget!)}',
      [...managers, ...finance],
      {'pct': (share * 100).round()},
    );
  }
  for (final person in {for (final t in open) t.owner}) {
    if (person.isEmpty) continue;
    final load = weekLoad(
      person,
      monday,
      plans ?? [(plan: p, name: '')],
      leave,
      asOf: now,
    );
    if (load.share > 1) {
      add('AUTO-09', '$person:${day(monday)}', managers, {
        'who': person,
        'hours': load.hours.round(),
        'cap': load.capacity,
      });
    }
  }
  for (final x in p.milestones) {
    if (p.milestoneDone(x)) {
      add('AUTO-12', x.id, finance.isEmpty ? managers : finance, {
        'name': x.name,
      });
      continue;
    }
    final at = p.milestoneForecast(x, schedule);
    final ref = p.milestoneReference(x);
    if (at != null && ref != null && at.isAfter(ref)) {
      add(
        'AUTO-13',
        '${x.id}:${day(at)}',
        [...managers, ...sponsors],
        {'name': x.name, 'date': at, 'ref': ref},
      );
    }
  }
  for (final g in p.gates) {
    if (g.status != GateStatus.requested) continue;
    add(
      'AUTO-14',
      '${g.id}:${day(g.requested)}',
      sponsors.isEmpty ? managers : sponsors,
      {'name': g.name, 'count': g.evidence.length - g.ready},
    );
  }
  return out;
}

String _plain(double n) => n == n.roundToDouble() ? '${n.toInt()}' : '$n';

/// Runs each new event once, as the server does: records it, and applies
/// what it changes. Returns how many ran. Used by the local preview.
int runAutomations(
  ProjectPlan p, {
  required List<String> managers,
  required String Function(AutomationEvent) say,
  String? only,
  DateTime? asOf,
}) {
  final done = {for (final r in p.runs) r.key};
  final fresh = [
    for (final e in automationEvents(p, managers: managers, asOf: asOf))
      if (!done.contains(e.key) &&
          (only == null
              ? p.automations[e.rule] == true &&
                    automationAllowed(e.rule, p.mode)
              : e.rule == only))
        e,
  ];
  final at = DateTime.now().toUtc().toIso8601String();
  for (final e in fresh) {
    if (e.rule == 'AUTO-07') {
      final d = p.deliverable(e.key.split(':')[1])!;
      d.reviewers = [
        for (final id in p.confirmersOf(d, managers))
          if (p.hasConfirmed(d, id)) id,
        ...e.to,
      ];
      d.reviewer = d.reviewers.first;
      d.note(
        'Waited ${e.facts['count']} working days, so the review moved to '
        'another project manager',
      );
    }
    if (e.rule == 'AUTO-05') p.snapshots.insert(0, snapshotOf(p, ''));
    p.runs.insert(
      0,
      AutomationRun(at: at, rule: e.rule, key: e.key, result: say(e)),
    );
  }
  return fresh.length;
}

/// The plan's facts today, frozen with a note.
PlanSnapshot snapshotOf(ProjectPlan p, String narrative) => PlanSnapshot({
  'id': newPlanId('s'),
  'at': DateTime.now().toUtc().toIso8601String(),
  'narrative': narrative,
  'facts': {
    'milestones': [
      for (final m in p.milestones)
        {'name': m.name, 'date': m.date == null ? null : isoDay(m.date!)},
    ],
    'delivery': deliveryProgress(p).share,
    'completion': taskProgress(p).share,
  },
});
