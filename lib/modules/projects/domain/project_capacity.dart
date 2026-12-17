import 'plan_schedule.dart';
import 'project_plan.dart';
import 'work_calendar.dart';

/// Someone's approved time off.
typedef Leave = ({String person, DateTime from, DateTime to, String reason});

/// A plan and the project's name, for workload across projects.
typedef NamedPlan = ({ProjectPlan plan, String name});

/// Hours of one task that fall in a week.
typedef Allocation = ({String project, String task, double hours});

/// Someone's week: hours booked against the hours they work.
class WeekLoad {
  const WeekLoad({required this.capacity, required this.items});
  final int capacity;
  final List<Allocation> items;

  double get hours => items.fold(0, (sum, i) => sum + i.hours);

  /// Booked as a share of their hours; 0 when they are away.
  double get share => capacity == 0 ? 0 : hours / capacity;
  bool get away => capacity == 0;
}

/// [person]'s week from [monday] over every plan. Closed projects and
/// drafts don't count, and a plan listed twice counts once.
WeekLoad weekLoad(
  String person,
  DateTime monday,
  List<NamedPlan> plans,
  List<Leave> leave, {
  DateTime? asOf,
}) {
  final friday = addDays(monday, 4);
  bool off(DateTime d) => leave.any(
    (l) => l.person == person && !d.isBefore(l.from) && !d.isAfter(l.to),
  );
  final days = workDaysIn(monday, friday).where((d) => !off(d)).length;
  final seen = <String>{};
  final items = <Allocation>[];
  for (final (:plan, :name) in plans) {
    if (plan.closed || plan.draft) continue;
    final work = [
      for (final t in plan.tasks)
        if (t.owner == person && (t.effort ?? 0) > 0 && t.open) t,
    ];
    if (work.isEmpty) continue;
    final schedule = PlanSchedule.of(plan, asOf: asOf);
    for (final t in work) {
      final slot = schedule[t.id];
      if (slot == null) continue;
      final span = workDaysIn(slot.start, slot.end);
      final inWeek = span
          .where((d) => !d.isBefore(monday) && !d.isAfter(friday))
          .length;
      if (inWeek == 0 || !seen.add('${plan.projectId}:${t.id}')) continue;
      items.add((
        project: name,
        task: t.title,
        hours: t.effort! / span.length * inWeek,
      ));
    }
  }
  return WeekLoad(capacity: days * workHoursPerDay, items: items);
}

/// The Mondays of this week and the [count] - 1 after it.
List<DateTime> comingWeeks(int count, {DateTime? asOf}) {
  final first = mondayOf(asOf ?? today());
  return [for (var i = 0; i < count; i++) addDays(first, 7 * i)];
}

typedef CapacityConflict = ({
  String person,
  DateTime week,
  WeekLoad load,
  List<(String person, double share)> room,
});

/// Weeks in the next three where someone has more than they can do, and up
/// to two people on the [team] with room that week.
List<CapacityConflict> capacityConflicts(
  Iterable<String> people,
  Iterable<String> team,
  List<NamedPlan> plans,
  List<Leave> leave, {
  DateTime? asOf,
}) => [
  for (final person in people)
    for (final week in comingWeeks(3, asOf: asOf))
      if (weekLoad(person, week, plans, leave, asOf: asOf) case final load
          when load.share > 1)
        (
          person: person,
          week: week,
          load: load,
          room: [
            for (final other in team)
              if (other != person)
                if (weekLoad(other, week, plans, leave, asOf: asOf)
                    case final free when !free.away && free.share < .6)
                  (other, free.share),
          ].take(2).toList(),
        ),
];
