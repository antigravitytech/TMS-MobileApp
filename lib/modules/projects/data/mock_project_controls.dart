import '../domain/project.dart';
import '../domain/project_controls.dart';
import '../domain/project_plan.dart';

typedef SeededPlan = ({
  List<Deliverable> deliverables,
  List<PlanTask> tasks,
  List<PlanMilestone> milestones,
  ProjectControls controls,
});

/// Chains tasks one after another from [start]: `(id, title, deliverable,
/// owner, days, effort, done)`.
List<PlanTask> _chain(
  DateTime start,
  List<(String, String, String, String, int, double?, PlanTaskState)> rows,
) {
  final out = <PlanTask>[];
  var next = start;
  for (final (id, title, deliverable, owner, days, effort, state) in rows) {
    final task = PlanTask(
      id: id,
      title: title,
      deliverable: deliverable,
      owner: owner,
      start: next,
      duration: days,
      state: state,
      effort: effort,
      deps: [if (out.isNotEmpty) out.last.id],
    );
    out.add(task);
    next = addWorkingDays(task.end, 1);
  }
  return out;
}

Baseline _baseline(
  List<PlanTask> tasks,
  List<PlanMilestone> ms,
  DateTime at,
  String by,
  int slip,
) => Baseline(
  version: 1,
  at: at,
  by: by,
  tasks: {
    for (final t in tasks)
      t.id: (
        t.state == PlanTaskState.done
            ? t.start
            : t.start.subtract(Duration(days: slip)),
        t.state == PlanTaskState.done
            ? t.end
            : t.end.subtract(Duration(days: slip)),
      ),
  },
  milestones: {for (final m in ms) m.id: m.date},
);

/// The richer demo plans: POS rollout in Advanced mode and Q4 hiring in
/// Intermediate mode. Null for the others.
SeededPlan? seededControls(ProjectItem project, String me) {
  final now = DateTime.now();
  DateTime at(int days) => DateTime(now.year, now.month, now.day + days);
  const done = PlanTaskState.done, doing = PlanTaskState.doing;
  const todo = PlanTaskState.todo;
  if (project.id == 'mock-pos') {
    final owner = project.owner;
    Deliverable d(
      String id,
      String name,
      DeliverableState state,
      double budget,
    ) => Deliverable(
      id: id,
      name: name,
      owner: owner,
      reviewer: owner,
      state: state,
      budget: budget,
      acceptedVersion: state == DeliverableState.accepted ? 1 : null,
      acceptedBy: state == DeliverableState.accepted ? owner : null,
    );
    final deliverables = [
      d('d0', 'Solution design', DeliverableState.accepted, 2e6),
      d('d1', 'Lagos site live', DeliverableState.accepted, 2e6),
      d('d2', 'Abuja site live', DeliverableState.inProgress, 2.5e6),
      d('d3', 'Kano site live', DeliverableState.notStarted, 2.5e6),
      d('d4', 'Staff trained & handed over', DeliverableState.notStarted, 1e6),
    ];
    final tasks = _chain(at(-42), [
      ('pos-t0', 'Requirements workshops', 'd0', owner, 3, 24, done),
      ('pos-t1', 'Solution design document', 'd0', owner, 4, 32, done),
      ('pos-t2', 'Install POS — Lagos', 'd1', 'Tunde Bakare', 5, 40, done),
      ('pos-t3', 'Train Lagos staff', 'd1', 'Tunde Bakare', 2, 16, done),
      ('pos-t4', 'Install POS — Abuja', 'd2', 'Tunde Bakare', 14, 190, doing),
      ('pos-t5', 'Train Abuja staff', 'd2', 'Tunde Bakare', 2, 16, todo),
      ('pos-t6', 'Install POS — Kano', 'd3', 'Tunde Bakare', 6, 96, todo),
      ('pos-t7', 'Train Kano staff', 'd3', 'Tunde Bakare', 2, 16, todo),
      ('pos-t8', 'Train-the-trainer', 'd4', 'Sarah Johnson', 2, 16, todo),
      ('pos-t9', 'Support handover', 'd4', 'Sarah Johnson', 1, 8, todo),
    ]);
    final milestones = [
      PlanMilestone(
        id: 'pos-m0',
        name: 'Design approved',
        date: at(-33),
        deliverables: const ['d0'],
      ),
      PlanMilestone(
        id: 'pos-m1',
        name: 'Lagos live',
        date: at(-22),
        deliverables: const ['d1'],
      ),
      PlanMilestone(
        id: 'pos-m2',
        name: 'Abuja live',
        date: at(-9),
        deliverables: const ['d2'],
      ),
      PlanMilestone(
        id: 'pos-m3',
        name: 'Kano live',
        date: at(0),
        deliverables: const ['d3'],
      ),
      PlanMilestone(
        id: 'pos-m4',
        name: 'Programme handover',
        date: at(3),
        deliverables: const ['d4'],
      ),
    ];
    return (
      deliverables: deliverables,
      tasks: tasks,
      milestones: milestones,
      controls: ProjectControls(
        budget: 10e6,
        revenue: 13.5e6,
        entries: [
          BudgetEntry(
            id: 'e1',
            kind: EntryKind.actual,
            amount: 1.6e6,
            label: 'Design & workshops',
            at: at(-34),
          ),
          BudgetEntry(
            id: 'e2',
            kind: EntryKind.actual,
            amount: 2.9e6,
            label: 'Lagos hardware and install',
            at: at(-20),
          ),
          BudgetEntry(
            id: 'e3',
            kind: EntryKind.commitment,
            amount: 1.2e6,
            label: 'Abuja terminals',
            supplier: 'Paystack Terminal',
            at: at(-9),
          ),
        ],
        costBaseline: (
          bac: 10e6,
          approved: at(-42),
          curve: [
            (at(-42), 0),
            (at(-33), 2e6),
            (at(-22), 4e6),
            (at(-3), 5e6),
            (at(10), 8e6),
            (at(20), 10e6),
          ],
        ),
        baselines: [_baseline(tasks, milestones, at(-42), owner, 10)],
        risks: [
          ProjectRisk(
            id: 'r1',
            title: 'Terminal shipment delayed at port',
            owner: owner,
            opened: at(0),
            impact: 'high',
            next: 'Order spares early; track the shipment weekly',
          ),
          ProjectRisk(
            id: 'r2',
            title: 'Site power unstable in Kano',
            owner: owner,
            opened: at(0),
            next: 'Confirm generator backup before install',
          ),
        ],
        gates: [
          StageGate(
            id: 'g1',
            name: 'Design gate',
            status: GateStatus.approved,
            evidence: const [
              ('Solution design signed', true),
              ('Security review', true),
            ],
            decidedBy: 'Chioma Okafor',
            at: at(-34),
          ),
          const StageGate(
            id: 'g2',
            name: 'Abuja go-live readiness',
            status: GateStatus.requested,
            evidence: [
              ('Site survey signed', true),
              ('Network test passed', true),
              ('Staff rota approved', false),
            ],
          ),
          const StageGate(
            id: 'g3',
            name: 'Kano go-live readiness',
            evidence: [
              ('Site survey signed', false),
              ('Generator backup confirmed', false),
            ],
          ),
        ],
        decisions: [
          ProjectDecision(
            id: 'dc1',
            title: 'Approve 4 extra POS terminals for Abuja',
            requested: at(-6),
            requiredBy: at(2),
            affects: const ['pos-m2', 'pos-m3', 'pos-m4'],
          ),
        ],
        benefits: [
          Benefit(
            id: 'b1',
            name: 'Average checkout time',
            baseline: '4.0 min',
            target: '2.8 min',
            owner: 'Chioma Okafor',
            due: at(87),
            status: 'Not yet measured',
          ),
        ],
      ),
    );
  }
  if (project.id == 'mock-hiring') {
    Deliverable d(
      String id,
      String name,
      DeliverableState state,
      double budget,
    ) => Deliverable(
      id: id,
      name: name,
      owner: me,
      reviewer: me,
      state: state,
      budget: budget,
    );
    final deliverables = [
      d('h0', 'Role profiles signed', DeliverableState.accepted, 0.5e6),
      d('h1', 'Shortlist agreed', DeliverableState.submitted, 1.5e6),
      d('h2', 'Offers accepted', DeliverableState.notStarted, 2e6),
    ];
    final tasks = _chain(at(-15), [
      ('hr-t0', 'Write role profiles', 'h0', me, 3, 18, done),
      ('hr-t1', 'Post the adverts', 'h1', 'Sarah Johnson', 2, 10, done),
      ('hr-t2', 'Screen applications', 'h1', 'Tunde Bakare', 6, 120, doing),
      ('hr-t3', 'Run interviews', 'h2', 'David Mensah', 5, 40, todo),
      ('hr-t4', 'Send offers', 'h2', me, 2, 8, todo),
    ]);
    final milestones = [
      PlanMilestone(
        id: 'hr-m0',
        name: 'Shortlist ready',
        date: at(1),
        deliverables: const ['h1'],
      ),
      PlanMilestone(
        id: 'hr-m1',
        name: 'Offers out',
        date: at(12),
        deliverables: const ['h2'],
      ),
    ];
    return (
      deliverables: deliverables,
      tasks: tasks,
      milestones: milestones,
      controls: ProjectControls(
        budget: 4.5e6,
        entries: [
          BudgetEntry(
            id: 'he1',
            kind: EntryKind.actual,
            amount: 300e3,
            label: 'Job board adverts',
            at: at(-12),
          ),
          BudgetEntry(
            id: 'he2',
            kind: EntryKind.actual,
            amount: 720e3,
            label: 'Recruiter fee (part) INV-1042',
            at: at(-6),
          ),
          BudgetEntry(
            id: 'he3',
            kind: EntryKind.commitment,
            amount: 180e3,
            label: 'Assessment platform — 12 months',
            at: at(-10),
          ),
          BudgetEntry(
            id: 'he4',
            kind: EntryKind.actual,
            amount: 120e3,
            label: 'Assessment platform invoice INV-1057',
            consumes: 'he3',
            at: at(-4),
          ),
        ],
        baselines: [_baseline(tasks, milestones, at(-15), me, 3)],
        changes: [
          ScopeChange(
            id: 'c1',
            title: 'Add a graduate trainee role',
            by: 'Sarah Johnson',
            at: at(-2),
            days: 3,
            cost: 250e3,
          ),
        ],
      ),
    );
  }
  return null;
}
