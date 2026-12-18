part of 'live_family_plans_repository.dart';

List<_Json> _milestones(_Json project) =>
    (project['milestones'] as List).cast<_Json>();

String? _relationId(_Json row, String field) =>
    (row[field] as _Json?)?['id'] as String? ?? row['${field}_id'] as String?;

String _name(_Json? person) {
  if (person == null) return '';
  final name = [
    person['first_name'] as String? ?? '',
    person['last_name'] as String? ?? '',
  ].join(' ').trim();
  return name.isEmpty ? person['email'] as String? ?? '' : name;
}

List<PlanMember> _members(List<_Json> rows) => [
  for (final row in rows)
    if (row['status'] == 'active')
      if (row['user'] case final _Json user)
        (
          id: user['id'] as String,
          name: _name(user),
          photo: user['photo'] as String?,
        ),
];

FamilyPlan _plan(_Json project, List<_Json> tasks) {
  final milestones = [..._milestones(project)]
    ..sort((a, b) => (a['position'] as int).compareTo(b['position'] as int));
  final byMilestone = <String?, List<_Json>>{};
  for (final task in tasks) {
    (byMilestone[_relationId(task, 'milestone')] ??= []).add(task);
  }
  final steps = <FamilyPlanStep>[];
  for (final milestone in milestones) {
    final id = milestone['id'] as String;
    final linked = byMilestone.remove(id);
    if (linked != null) {
      // A stage's steps come due one after another.
      linked.sort(
        (a, b) => (a['due_date'] as String? ?? '').compareTo(
          b['due_date'] as String? ?? '',
        ),
      );
      steps.addAll(linked.map(_task));
    } else {
      steps.add(
        FamilyPlanStep(
          id: id,
          title: milestone['name'] as String,
          owner: '',
          status: (milestone['progress'] as num? ?? 0) >= 100
              ? PlanStepStatus.completed
              : PlanStepStatus.notStarted,
        ),
      );
    }
  }
  steps.addAll(byMilestone.values.expand((rows) => rows.map(_task)));
  final stats = project['stats'] as _Json;
  return FamilyPlan(
    id: project['id'] as String,
    title: project['name'] as String,
    steps: steps,
    completed: (stats['completed_tasks'] as num? ?? 0).toInt(),
    total: (stats['total_tasks'] as num? ?? 0).toInt(),
    progress: ((stats['progress'] as num? ?? 0) / 100).clamp(0.0, 1.0),
  );
}

FamilyPlanStep _task(_Json row) {
  final status = switch (row['status']) {
    'in_progress' => PlanStepStatus.inProgress,
    'returned' => PlanStepStatus.returned,
    'submitted' => PlanStepStatus.submitted,
    'completed' => PlanStepStatus.completed,
    _ => PlanStepStatus.notStarted,
  };
  final permissions = row['permissions'] as _Json? ?? const {};
  bool can(String verb) => permissions['can_$verb'] == true;
  return FamilyPlanStep(
    id: row['id'] as String,
    title: row['title'] as String,
    owner: _name(row['assignee'] as _Json?),
    status: status,
    action: switch (status) {
      PlanStepStatus.completed when can('reopen') || can('edit') =>
        PlanStepAction.reopen,
      PlanStepStatus.submitted when can('approve') => PlanStepAction.approve,
      PlanStepStatus.completed || PlanStepStatus.submitted => null,
      _ when can('complete') => PlanStepAction.complete,
      _ when can('submit') => PlanStepAction.submit,
      _ when can('start') => PlanStepAction.start,
      _ => null,
    },
  );
}
