import 'package:intl/intl.dart';

import 'family_plan.dart';

final _day = DateFormat('yyyy-MM-dd');

/// Who does each step of [draft], under which milestone, and by when.
///
/// Simple plans give every step its own milestone, due on the plan's date.
/// Intermediate plans put each stage under one milestone, and a step is due
/// once the days of the steps before it have passed, but never after the
/// plan's date. A step with no owner goes to the members in turn.
PendingPlan familyPlanSchedule(PlanDraft draft, {DateTime? now}) {
  final clock = now ?? DateTime.now();
  final today = DateTime(clock.year, clock.month, clock.day);
  final staged = draft.mode > 0;
  final days = draft.steps.fold(0, (sum, step) => sum + step.days);
  var target =
      draft.date ?? today.add(Duration(days: staged && days > 0 ? days : 30));
  if (target.isBefore(today)) target = today;
  final stages = <String>[];
  var elapsed = 0;
  final steps = <PendingStep>[];
  for (final (i, step) in draft.steps.indexed) {
    final assignee = step.owner ?? draft.members[i % draft.members.length].id;
    if (!staged) {
      steps.add((
        title: step.title,
        assignee: assignee,
        milestone: step.title,
        position: i,
        due: _day.format(target),
      ));
      continue;
    }
    final stage = step.stage ?? '';
    if (!stages.contains(stage)) stages.add(stage);
    elapsed += step.days;
    final due = today.add(Duration(days: elapsed));
    steps.add((
      title: step.title,
      assignee: assignee,
      milestone: stage,
      position: stages.indexOf(stage),
      due: _day.format(due.isAfter(target) ? target : due),
    ));
  }
  return (projectId: '', dueDate: _day.format(target), steps: steps);
}
