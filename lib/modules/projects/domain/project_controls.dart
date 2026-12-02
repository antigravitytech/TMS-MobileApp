/// Money spent (an approved actual) or promised (a commitment).
enum EntryKind { actual, commitment }

class BudgetEntry {
  const BudgetEntry({
    required this.id,
    required this.kind,
    required this.amount,
    required this.label,
    required this.at,
    this.supplier = '',
    this.consumes,
  });
  final String id, label, supplier;
  final EntryKind kind;

  /// Naira.
  final double amount;
  final DateTime at;

  /// The commitment an actual invoices against.
  final String? consumes;
}

typedef CostBaseline = ({
  double bac,
  DateTime approved,
  List<(DateTime, double)> curve,
});

/// A frozen plan: each task's planned start and finish, and milestone dates.
class Baseline {
  const Baseline({
    required this.version,
    required this.at,
    this.approved = true,
    this.by = '',
    this.note = '',
    this.tasks = const {},
    this.milestones = const {},
  });
  final int version;
  final DateTime at;
  final bool approved;
  final String by, note;
  final Map<String, (DateTime, DateTime)> tasks;
  final Map<String, DateTime?> milestones;
}

class ProjectRisk {
  const ProjectRisk({
    required this.id,
    required this.title,
    required this.owner,
    required this.opened,
    this.issue = false,
    this.impact = 'medium',
    this.likelihood = 'medium',
    this.next = '',
    this.open = true,
  });
  final String id, title, owner, impact, likelihood, next;
  final DateTime opened;

  /// An issue has already happened; a risk might.
  final bool issue;
  final bool open;
}

enum ChangeStatus { pending, approved, rejected }

class ScopeChange {
  const ScopeChange({
    required this.id,
    required this.title,
    required this.by,
    required this.at,
    this.status = ChangeStatus.pending,
    this.days = 0,
    this.cost = 0,
  });
  final String id, title, by;
  final DateTime at;
  final ChangeStatus status;
  final int days;
  final double cost;
}

enum GateStatus { notStarted, requested, approved, conditional, rejected }

class StageGate {
  const StageGate({
    required this.id,
    required this.name,
    this.mandatory = true,
    this.status = GateStatus.notStarted,
    this.evidence = const [],
    this.decidedBy = '',
    this.at,
    this.reason = '',
  });
  final String id, name, decidedBy, reason;
  final bool mandatory;
  final GateStatus status;
  final List<(String, bool)> evidence;
  final DateTime? at;
}

class ProjectDecision {
  const ProjectDecision({
    required this.id,
    required this.title,
    this.decided = false,
    this.decision = '',
    this.by = '',
    this.at,
    this.requested,
    this.requiredBy,
    this.affects = const [],
  });
  final String id, title, decision, by;
  final bool decided;
  final DateTime? at, requested, requiredBy;

  /// Milestone ids the decision holds up.
  final List<String> affects;
}

class Benefit {
  const Benefit({
    required this.id,
    required this.name,
    required this.baseline,
    required this.target,
    required this.owner,
    this.due,
    this.status = '',
  });
  final String id, name, baseline, target, owner, status;
  final DateTime? due;
}

/// A weekly promise report frozen when saved.
typedef PlanSnapshot = ({String id, DateTime at, String narrative});

/// Intermediate and Advanced plan controls: money, baselines, governance
/// and reports.
class ProjectControls {
  const ProjectControls({
    this.budget = 0,
    this.revenue,
    this.entries = const [],
    this.costBaseline,
    this.baselines = const [],
    this.risks = const [],
    this.changes = const [],
    this.gates = const [],
    this.decisions = const [],
    this.benefits = const [],
    this.snapshots = const [],
  });

  /// Budget cap and contracted revenue, in naira.
  final double budget;
  final double? revenue;
  final List<BudgetEntry> entries;
  final CostBaseline? costBaseline;
  final List<Baseline> baselines;
  final List<ProjectRisk> risks;
  final List<ScopeChange> changes;
  final List<StageGate> gates;
  final List<ProjectDecision> decisions;
  final List<Benefit> benefits;
  final List<PlanSnapshot> snapshots;

  ProjectControls copyWith({
    List<BudgetEntry>? entries,
    List<Baseline>? baselines,
    List<ProjectRisk>? risks,
    List<ScopeChange>? changes,
    List<StageGate>? gates,
    List<ProjectDecision>? decisions,
    List<PlanSnapshot>? snapshots,
  }) => ProjectControls(
    budget: budget,
    revenue: revenue,
    entries: entries ?? this.entries,
    costBaseline: costBaseline,
    baselines: baselines ?? this.baselines,
    risks: risks ?? this.risks,
    changes: changes ?? this.changes,
    gates: gates ?? this.gates,
    decisions: decisions ?? this.decisions,
    benefits: benefits,
    snapshots: snapshots ?? this.snapshots,
  );
}
