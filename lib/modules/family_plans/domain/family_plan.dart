typedef PlanMember = ({String id, String name});
typedef PlanDraft = ({
  String title,
  int mode,
  List<String> steps,
  List<PlanMember> members,
});
typedef PendingPlan = ({
  String projectId,
  String dueDate,
  List<({String title, String assignee})> steps,
});
typedef FamilyPlans = ({
  List<FamilyPlan> plans,
  List<PlanMember> members,
  PendingPlan? pending,
});

enum PlanStepAction {
  toggle,
  start('start-task'),
  submit('submit-task'),
  approve('approve-task'),
  complete('complete-task'),
  reopen('reopen-task');

  const PlanStepAction([this.endpoint]);
  final String? endpoint;
}

enum PlanStepStatus { notStarted, inProgress, returned, submitted, completed }

class FamilyPlanStep {
  const FamilyPlanStep({
    required this.id,
    required this.title,
    required this.owner,
    required this.status,
    this.action,
  });

  final String id, title, owner;
  final PlanStepStatus status;
  final PlanStepAction? action;

  bool get done => status == PlanStepStatus.completed;
}

class FamilyPlan {
  const FamilyPlan({
    required this.id,
    required this.title,
    required this.steps,
    required this.completed,
    required this.total,
    required this.progress,
  });

  final String id, title;
  final List<FamilyPlanStep> steps;
  final int completed, total;
  final double progress;
}

class PlanNeedsReviewer implements Exception {
  const PlanNeedsReviewer();
}
