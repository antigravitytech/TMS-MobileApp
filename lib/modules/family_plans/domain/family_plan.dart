typedef PlanMember = ({String id, String name, String? photo});

/// One step of a new plan. [stage] groups Intermediate steps; Simple steps
/// have none. [owner] is a member id, or null to share steps out in turn.
typedef PlanStepDraft = ({
  String title,
  String? stage,
  String? owner,
  int days,
});

/// A new plan: [mode] is 0 Simple, 1 Intermediate or 2 Advanced. [date] is
/// when it happens, and [budget] is in whole naira.
typedef PlanDraft = ({
  String title,
  int mode,
  List<PlanStepDraft> steps,
  List<PlanMember> members,
  DateTime? date,
  int? budget,
});

/// A step still to be written: its task, and the milestone it sits under,
/// by name and position.
typedef PendingStep = ({
  String title,
  String assignee,
  String milestone,
  int position,
  String due,
});
typedef PendingPlan = ({
  String projectId,
  String dueDate,
  List<PendingStep> steps,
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
