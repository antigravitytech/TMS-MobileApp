import 'dart:math' as math;

import 'project_controls.dart';
import 'project_plan.dart';
import 'project_rules.dart';

DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);

typedef MoneySummary = ({
  double budget,
  double actual,
  double commitments,
  double remaining,
  double forecast,
  double available,
  double exposure,
});

/// Budget figures, following the web's definitions: forecast is actual plus
/// outstanding commitments plus what's left on unaccepted deliverables.
MoneySummary money(ProjectDetail p) {
  final c = p.controls;
  double spentOn(String id) => c.entries
      .where((e) => e.kind == EntryKind.actual && e.consumes == id)
      .fold(0, (n, e) => n + e.amount);
  final actual = c.entries
      .where((e) => e.kind == EntryKind.actual)
      .fold<double>(0, (n, e) => n + e.amount);
  final commitments = c.entries
      .where((e) => e.kind == EntryKind.commitment)
      .fold<double>(0, (n, e) => n + math.max(0, e.amount - spentOn(e.id)));
  final planned = p.deliverables
      .where(
        (d) =>
            d.state != DeliverableState.accepted &&
            d.state != DeliverableState.cancelled,
      )
      .fold<double>(0, (n, d) => n + (d.budget ?? 0));
  final remaining = math.max(0.0, planned - commitments);
  final forecast = actual + commitments + remaining;
  return (
    budget: c.budget,
    actual: actual,
    commitments: commitments,
    remaining: remaining,
    forecast: forecast,
    available: c.budget - actual - commitments,
    exposure: c.budget <= 0 ? 0 : forecast / c.budget,
  );
}

typedef EarnedValue = ({
  double pv,
  double ev,
  double ac,
  double bac,
  DateTime approved,
});

/// Earned value against the approved cost baseline, or null without one.
EarnedValue? earnedValue(ProjectDetail p, DateTime today) {
  final base = p.controls.costBaseline;
  if (base == null || base.curve.isEmpty) return null;
  var pv = 0.0;
  for (final (at, amount) in base.curve) {
    if (!at.isAfter(today)) pv = amount;
  }
  final ev = p.deliverables
      .where((d) => d.state == DeliverableState.accepted)
      .fold<double>(0, (n, d) => n + (d.budget ?? 0));
  return (
    pv: pv,
    ev: ev,
    ac: money(p).actual,
    bac: base.bac,
    approved: base.approved,
  );
}

/// The Monday of [d]'s week.
DateTime weekOf(DateTime d) =>
    _day(d).subtract(Duration(days: d.weekday - DateTime.monday));

/// Each owner's booked share of a 40-hour week, for [weeks] weeks from
/// this one. Effort is spread evenly over a task's working days.
Map<String, List<double>> workload(
  ProjectDetail p,
  DateTime today, {
  int weeks = 6,
}) {
  final start = weekOf(today);
  final out = <String, List<double>>{};
  for (final t in p.tasks.where((t) => t.open)) {
    final perDay = (t.effort ?? t.duration * 8) / t.duration;
    final row = out.putIfAbsent(t.owner, () => List.filled(weeks, 0));
    for (var i = 0; i < t.duration; i++) {
      final day = addWorkingDays(t.start, i);
      final w = day.difference(start).inDays ~/ 7;
      if (day.isBefore(start) || w >= weeks) continue;
      row[w] += perDay / 40;
    }
  }
  return out;
}

typedef CapacityConflict = ({
  String person,
  DateTime week,
  double share,
  List<(String, double)> room,
});

/// Weeks someone is booked past capacity, with who has room that week.
List<CapacityConflict> capacityConflicts(ProjectDetail p, DateTime today) {
  final load = workload(p, today);
  final start = weekOf(today);
  final people = {...p.people.keys, ...load.keys};
  return [
    for (final MapEntry(key: person, value: weeks) in load.entries)
      for (final (w, share) in weeks.indexed)
        if (share > 1)
          (
            person: person,
            week: start.add(Duration(days: 7 * w)),
            share: share,
            room: ([
              for (final other in people)
                if (other != person && (load[other]?[w] ?? 0) < .8)
                  (other, load[other]?[w] ?? 0.0),
            ]..sort((a, b) => a.$2.compareTo(b.$2))).take(2).toList(),
          ),
  ];
}

/// Tasks after a slip of [days] working days on [taskId], following
/// finish-to-start dependencies. The live plan isn't changed.
List<PlanTask> ripple(List<PlanTask> tasks, String taskId, int days) {
  final byId = {for (final t in tasks) t.id: t};
  final root = byId[taskId];
  if (root == null || days <= 0) return tasks;
  byId[taskId] = root.moved(addWorkingDays(root.start, days));
  var changed = true;
  // Push successors until nothing moves; plans are small.
  for (var guard = 0; changed && guard < tasks.length + 1; guard++) {
    changed = false;
    for (final t in byId.values.toList()) {
      for (final dep in t.deps) {
        final before = byId[dep];
        if (before == null) continue;
        final earliest = addWorkingDays(before.end, 1);
        if (byId[t.id]!.start.isBefore(earliest)) {
          byId[t.id] = byId[t.id]!.moved(earliest);
          changed = true;
        }
      }
    }
  }
  return [for (final t in tasks) byId[t.id]!];
}

/// The open task ending last in each threatened deliverable.
Set<String> criticalTasks(ProjectDetail p) {
  final late = {
    for (final m in p.milestones)
      if (milestoneLate(p, m) > 0) ...m.deliverables,
  };
  return {
    for (final d in late)
      ?(p.tasks.where((t) => t.deliverable == d && t.open).toList()
            ..sort((a, b) => b.end.compareTo(a.end)))
          .firstOrNull
          ?.id,
  };
}

enum ExceptionKind { milestone, budget, capacity, gate, blocked }

typedef ControlException = ({ExceptionKind kind, String title, String detail});

/// Everything the command centre flags, worst first. [detail] carries the
/// facts the screen words: dates, shares or names.
List<ControlException> exceptions(ProjectDetail p, DateTime today) {
  final m = money(p);
  return [
    for (final ms in p.milestones)
      if (milestoneLate(p, ms) > 0)
        (kind: ExceptionKind.milestone, title: ms.name, detail: ms.id),
    if (m.budget > 0 && m.exposure >= .8)
      (kind: ExceptionKind.budget, title: '', detail: ''),
    for (final c in capacityConflicts(p, today))
      (
        kind: ExceptionKind.capacity,
        title: p.nameOf(c.person),
        detail: c.week.toIso8601String(),
      ),
    for (final g in p.controls.gates)
      if (g.status == GateStatus.requested)
        (kind: ExceptionKind.gate, title: g.name, detail: g.id),
    for (final t in p.tasks)
      if (t.state == PlanTaskState.blocked)
        (kind: ExceptionKind.blocked, title: t.title, detail: t.blocker),
  ];
}

/// Working days a decision has waited, and calendar days until it's needed.
(int waited, int? left) decisionClock(ProjectDecision d, DateTime today) => (
  d.requested == null ? 0 : workingDaysBetween(d.requested!, today),
  d.requiredBy == null
      ? null
      : _day(d.requiredBy!).difference(_day(today)).inDays,
);

typedef WeeklyReport = ({
  List<String> delivered,
  List<PlanTask> due,
  List<PlanTask> overdue,
  List<PlanTask> blocked,
  List<String> decisions,
});

/// The facts in this week's promise report.
WeeklyReport weeklyReport(ProjectDetail p, DateTime today) {
  final day = _day(today);
  final week = day.add(const Duration(days: 7));
  final c = p.controls;
  return (
    delivered: [
      for (final d in p.deliverables)
        if (d.state == DeliverableState.accepted &&
            d.history.any(
              (h) =>
                  h.text.startsWith('Accepted') &&
                  day.difference(_day(h.at)).inDays < 7,
            ))
          d.name,
    ],
    due: [
      for (final t in p.tasks)
        if (t.open && !t.end.isBefore(day) && t.end.isBefore(week)) t,
    ]..sort((a, b) => a.end.compareTo(b.end)),
    overdue: [
      for (final t in p.tasks)
        if (t.open && t.end.isBefore(day)) t,
    ],
    blocked: [
      for (final t in p.tasks)
        if (t.state == PlanTaskState.blocked) t,
    ],
    decisions: [
      for (final d in c.decisions)
        if (!d.decided) d.title,
      for (final ch in c.changes)
        if (ch.status == ChangeStatus.pending) ch.title,
      for (final g in c.gates)
        if (g.status == GateStatus.requested) g.name,
    ],
  );
}

/// Working days between a milestone's first-baseline date and its
/// forecast; null when either is missing.
int? baselineVariance(ProjectDetail p, PlanMilestone m) {
  final planned = p.controls.baselines.firstOrNull?.milestones[m.id] ?? m.date;
  final forecast = milestoneForecast(p, m);
  if (planned == null || forecast == null) return null;
  return forecast.isBefore(planned)
      ? -workingDaysBetween(forecast, planned)
      : workingDaysBetween(planned, forecast);
}
