import 'project_plan.dart';
import 'work_calendar.dart';

/// When a task really runs, once the work before it and today are taken
/// into account. [float] is how many working days it can slip before the
/// project's finish moves.
typedef TaskSlot = ({
  DateTime start,
  DateTime end,
  int days,
  int float,
  bool critical,
});

/// A what-if change to one task, for previews.
typedef TaskOverride = ({
  DateTime? start,
  int? duration,
  bool cancelled,
  bool unlinked,
});

TaskOverride overrideTask({
  DateTime? start,
  int? duration,
  bool cancelled = false,
  bool unlinked = false,
}) => (
  start: start,
  duration: duration,
  cancelled: cancelled,
  unlinked: unlinked,
);

/// The plan's dates. When tasks wait for each other in a circle, or use a
/// link that can't be scheduled, nothing is dated and the problem is named.
class PlanSchedule {
  const PlanSchedule._({
    this.tasks = const {},
    this.finish,
    this.cycle = const [],
    this.unsupported = false,
  });

  final Map<String, TaskSlot> tasks;
  final DateTime? finish;

  /// The tasks that wait for each other, ending where it starts.
  final List<String> cycle;
  final bool unsupported;

  bool get ok => cycle.isEmpty && !unsupported;
  TaskSlot? operator [](String id) => tasks[id];

  /// Schedules [p] as of [asOf] (today): unstarted work can't start in the
  /// past and unfinished work can't have finished.
  factory PlanSchedule.of(
    ProjectPlan p, {
    Map<String, TaskOverride> overrides = const {},
    DateTime? asOf,
  }) {
    final rows = [
      for (final t in p.tasks)
        if (t.state != PlanTaskState.cancelled &&
            overrides[t.id]?.cancelled != true)
          (
            id: t.id,
            state: t.state,
            start: overrides[t.id]?.start ?? t.start,
            days: switch (overrides[t.id]?.duration ?? t.duration) {
              final n when n > 0 => n,
              _ => 1,
            },
            deps: overrides[t.id]?.unlinked == true
                ? const <TaskLink>[]
                : t.deps,
          ),
    ];
    final cycle = findCycle({
      for (final t in rows) t.id: [for (final d in t.deps) d.id],
    });
    if (cycle != null) return PlanSchedule._(cycle: cycle);
    if (rows.any((t) => t.deps.any((d) => d.type != 'FS'))) {
      return const PlanSchedule._(unsupported: true);
    }
    final byId = {for (final t in rows) t.id: t};
    final next = <String, List<TaskLink>>{};
    final waits = {for (final t in rows) t.id: 0};
    for (final t in rows) {
      for (final d in t.deps) {
        if (!byId.containsKey(d.id)) continue;
        waits[t.id] = waits[t.id]! + 1;
        (next[d.id] ??= []).add((id: t.id, type: d.type, lag: d.lag));
      }
    }
    final order = [
      for (final t in rows)
        if (waits[t.id] == 0) t.id,
    ];
    for (var i = 0; i < order.length; i++) {
      for (final s in next[order[i]] ?? const <TaskLink>[]) {
        waits[s.id] = waits[s.id]! - 1;
        if (waits[s.id] == 0) order.add(s.id);
      }
    }
    final now = nextWorkDay(asOf ?? today());
    final starts = <String, DateTime>{}, ends = <String, DateTime>{};
    for (final id in order) {
      final t = byId[id]!;
      var start = nextWorkDay(t.start);
      for (final d in t.deps) {
        if (ends[d.id] case final end?) {
          start = laterOf(start, addWorkingDays(end, 1 + d.lag));
        }
      }
      if (t.state == PlanTaskState.todo) start = laterOf(start, now);
      var end = addWorkingDays(start, t.days - 1);
      if (t.state == PlanTaskState.doing || t.state == PlanTaskState.blocked) {
        end = laterOf(end, now);
      }
      starts[id] = start;
      ends[id] = end;
    }
    final finish = ends.values.fold(p.start, laterOf);
    final latest = <String, DateTime>{};
    final slots = <String, TaskSlot>{};
    for (final id in order.reversed) {
      var lastEnd = finish;
      for (final s in next[id] ?? const <TaskLink>[]) {
        final end = addWorkingDays(latest[s.id]!, -1 - s.lag);
        if (end.isBefore(lastEnd)) lastEnd = end;
      }
      final days = byId[id]!.days;
      latest[id] = addWorkingDays(lastEnd, -(days - 1));
      final float = workDiff(starts[id]!, latest[id]!);
      slots[id] = (
        start: starts[id]!,
        end: ends[id]!,
        days: days,
        float: float,
        critical: float <= 0,
      );
    }
    return PlanSchedule._(tasks: slots, finish: finish);
  }
}

/// The first circle of tasks waiting for each other, ending on the task it
/// starts from, or null. [waitsFor] maps each task to the ones before it.
List<String>? findCycle(Map<String, List<String>> waitsFor) {
  final done = <String>{};
  final path = <String>[];
  List<String>? visit(String id) {
    final at = path.indexOf(id);
    if (at >= 0) return [...path.sublist(at), id];
    if (done.contains(id)) return null;
    path.add(id);
    for (final before in waitsFor[id]!) {
      if (!waitsFor.containsKey(before)) continue;
      if (visit(before) case final found?) return found;
    }
    path.removeLast();
    done.add(id);
    return null;
  }

  for (final id in waitsFor.keys) {
    if (visit(id) case final found?) return found;
  }
  return null;
}

/// Whether making [task] wait for [before] would close a circle; the tasks
/// in it, or null.
List<String>? cycleIfLinked(ProjectPlan p, String task, String before) =>
    findCycle({
      for (final t in p.tasks)
        t.id: [for (final d in t.deps) d.id, if (t.id == task) before],
    });

extension PlanDates on ProjectPlan {
  /// What `update-plan` stores. Each task carries its scheduled finish,
  /// which is the date the real task shows in My tasks.
  Json toSave([PlanSchedule? known]) {
    final schedule = known ?? PlanSchedule.of(this);
    final out = toJson(wire: true);
    for (final t in (out['tasks'] as List).cast<Json>()) {
      final end = schedule[t['id'] as String]?.end;
      if (end != null) {
        t['due'] = isoDay(end);
      } else {
        t.putIfAbsent('due', () => null);
      }
    }
    return out;
  }

  /// The baseline the plan is measured against: the newest approved one.
  Baseline? get baseline => baselines.where((b) => b.approved).lastOrNull;

  /// When [d]'s work is expected to finish.
  DateTime? deliverableForecast(Deliverable d, PlanSchedule schedule) {
    if (!schedule.ok) return d.due;
    DateTime? end;
    for (final t in tasksOf(d.id)) {
      if (schedule[t.id] case final slot?) {
        end = end == null ? slot.end : laterOf(end, slot.end);
      }
    }
    return end ?? d.due;
  }

  /// Working days an open deliverable is behind its deadline: already past
  /// it, or expected to finish after it.
  int deliverableSlip(Deliverable d, PlanSchedule schedule, {DateTime? asOf}) {
    final due = d.due;
    if (due == null || d.cancelled || d.accepted) return 0;
    final now = asOf ?? today();
    var end = deliverableForecast(d, schedule) ?? due;
    if (due.isBefore(now)) end = laterOf(end, now);
    return end.isAfter(due) ? workDiff(due, end) : 0;
  }

  /// When everything [m] needs is expected to be finished.
  DateTime? milestoneForecast(PlanMilestone m, PlanSchedule schedule) {
    DateTime? end;
    for (final id in m.deliverables) {
      final d = deliverable(id);
      if (d == null) continue;
      if (deliverableForecast(d, schedule) case final at?) {
        end = end == null ? at : laterOf(end, at);
      }
    }
    return end;
  }

  /// The date [m] is held to: its baseline, else the one promised.
  DateTime? milestoneReference(PlanMilestone m) =>
      baseline?.milestones[m.id] ?? m.date;

  /// Reached: everything it needs was accepted.
  bool milestoneDone(PlanMilestone m) =>
      m.deliverables.isNotEmpty &&
      m.deliverables.every((id) => deliverable(id)?.accepted ?? false);

  /// Working days [m] is expected to miss its date by; 0 when on time,
  /// reached or undated.
  int milestoneSlip(PlanMilestone m, PlanSchedule schedule) {
    final ref = milestoneReference(m), at = milestoneForecast(m, schedule);
    if (milestoneDone(m) || ref == null || at == null) return 0;
    final days = workDiff(ref, at);
    return days < 0 ? 0 : days;
  }

  /// The open milestone promised soonest.
  PlanMilestone? get nextMilestone {
    final open = [
      for (final m in milestones)
        if (!milestoneDone(m)) m,
    ];
    if (open.isEmpty) return null;
    return open.reduce((a, b) {
      if (b.date == null) return a;
      return a.date == null || b.date!.isBefore(a.date!) ? b : a;
    });
  }

  /// The state a deliverable shows: a review state wins, otherwise its
  /// tasks say whether work has started.
  DeliverableState shownState(Deliverable d) => switch (d.state) {
    DeliverableState.notStarted || DeliverableState.inProgress =>
      tasks.any((t) => t.deliverable == d.id && t.state != PlanTaskState.todo)
          ? DeliverableState.inProgress
          : DeliverableState.notStarted,
    final state => state,
  };

  /// Starts the project on another date. Work that followed the old start
  /// follows the new one, and open deadlines move as far as their own work.
  void moveStart(DateTime to) {
    final was = start;
    if (to == was) return;
    final shift = workDiff(nextWorkDay(was), nextWorkDay(to));
    final before = PlanSchedule.of(this);
    final old = {
      for (final d in deliverables) d.id: deliverableForecast(d, before),
    };
    bool dated(Deliverable d, PlanSchedule s) =>
        tasksOf(d.id).any((t) => s[t.id] != null);
    final had = {
      for (final d in deliverables)
        if (dated(d, before)) d.id,
    };
    for (final t in tasks) {
      if (t.state == PlanTaskState.todo && t.start == was) t.start = to;
    }
    start = to;
    final after = PlanSchedule.of(this);
    for (final d in deliverables) {
      if (d.due == null || d.cancelled || d.accepted) continue;
      final moved = had.contains(d.id) && dated(d, after)
          ? workDiff(old[d.id]!, deliverableForecast(d, after)!)
          : shift;
      if (moved != 0) d.due = addWorkingDays(d.due!, moved);
    }
  }

  /// Freezes today's dates as the next baseline. False when the plan can't
  /// be scheduled.
  bool captureBaseline(String note, String by, {DateTime? asOf}) {
    final schedule = PlanSchedule.of(this, asOf: asOf);
    if (!schedule.ok) return false;
    baselines.add(
      Baseline(
        version: baselines.length + 1,
        at: asOf ?? today(),
        by: by,
        note: note,
        tasks: {
          for (final MapEntry(:key, :value) in schedule.tasks.entries)
            key: (value.start, value.end),
        },
        milestones: {
          for (final m in milestones)
            m.id: milestoneForecast(m, schedule) ?? m.date,
        },
      ),
    );
    return true;
  }
}
