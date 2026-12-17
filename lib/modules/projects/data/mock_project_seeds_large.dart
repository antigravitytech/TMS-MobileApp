part of 'mock_project_seeds.dart';

const _done = PlanTaskState.done, _doing = PlanTaskState.doing;
const _todo = PlanTaskState.todo;

/// Chains tasks one after another from [start]: `(id, title, deliverable,
/// owner, days, effort, state)`.
List<PlanTask> _chain(
  DateTime start,
  List<(String, String, String, String, int, double, PlanTaskState)> rows,
) {
  final out = <PlanTask>[];
  var next = nextWorkDay(start);
  for (final (id, title, deliverable, owner, days, effort, state) in rows) {
    out.add(
      PlanTask(
        id: id,
        title: title,
        deliverable: deliverable,
        owner: owner,
        start: next,
        duration: days,
        state: state,
        effort: effort,
        deps: [if (out.isNotEmpty) waitFor(out.last.id)],
      ),
    );
    next = addWorkingDays(next, days);
  }
  return out;
}

/// The first baseline: what was finished as it happened, and the rest
/// [slip] working days sooner than it is now expected.
void _freeze(ProjectPlan p, DateTime at, String by, int slip) {
  final now = PlanSchedule.of(p);
  p.baselines.add(
    Baseline(
      version: 1,
      at: at,
      by: by,
      note: 'Approved',
      tasks: {
        for (final t in p.tasks)
          if (now[t.id] case final slot?)
            t.id: t.state == _done
                ? (slot.start, slot.end)
                : (
                    addWorkingDays(slot.start, -slip),
                    addWorkingDays(slot.end, -slip),
                  ),
      },
      milestones: {for (final m in p.milestones) m.id: m.date},
    ),
  );
}

Deliverable _item(
  String id,
  String name,
  String owner,
  String reviewer,
  DeliverableState state,
  double budget,
) {
  final accepted = state == DeliverableState.accepted;
  final submitted = state == DeliverableState.submitted;
  return Deliverable(
    id: id,
    name: name,
    owner: owner,
    reviewer: reviewer,
    state: state,
    budget: budget,
    weight: budget / 1e6,
    submittedBy: submitted ? owner : null,
    submittedAt: submitted ? _at(-1) : null,
    acceptedVersion: accepted ? 1 : null,
    acceptedBy: accepted ? reviewer : null,
    acceptedAt: accepted ? _at(-12) : null,
  );
}

Map<String, bool> _rules(List<String> on) => {
  for (final rule in on) 'AUTO-$rule': true,
};

ProjectPlan _pos(ProjectItem project, String me) {
  final owner = project.owner;
  const tunde = 'Tunde Bakare', sarah = 'Sarah Johnson';
  PlanMilestone milestone(int i, String name, int day) => PlanMilestone(
    id: 'pos-m$i',
    name: name,
    date: _at(day),
    deliverables: ['d$i'],
  );
  final plan = ProjectPlan(
    projectId: project.id,
    mode: 'Advanced',
    outcome:
        'All three branches take card payments in under 3 minutes per customer',
    brief: 'Install, train and hand over branch by branch.',
    acceptOwner: owner,
    acceptOwners: [owner, if (me != owner) me],
    acceptRule: 'any',
    start: _at(-42),
    automations: _rules(['01', '06', '02', '03', '04', '07', '08', '13', '14']),
    deliverables: [
      for (final (id, name, person, state, budget) in [
        ('d0', 'Solution design', sarah, DeliverableState.accepted, 2e6),
        ('d1', 'Lagos site live', tunde, DeliverableState.accepted, 2e6),
        ('d2', 'Abuja site live', tunde, DeliverableState.inProgress, 2.5e6),
        ('d3', 'Kano site live', tunde, DeliverableState.notStarted, 2.5e6),
        (
          'd4',
          'Staff trained & handed over',
          sarah,
          DeliverableState.notStarted,
          1e6,
        ),
      ])
        _item(id, name, person, owner, state, budget),
    ],
    tasks: _chain(_at(-42), [
      ('pos-t0', 'Requirements workshops', 'd0', owner, 3, 24, _done),
      ('pos-t1', 'Solution design document', 'd0', owner, 4, 32, _done),
      ('pos-t2', 'Install POS — Lagos', 'd1', tunde, 5, 40, _done),
      ('pos-t3', 'Train Lagos staff', 'd1', tunde, 2, 16, _done),
      ('pos-t4', 'Install POS — Abuja', 'd2', tunde, 14, 190, _doing),
      ('pos-t5', 'Train Abuja staff', 'd2', tunde, 2, 16, _todo),
      ('pos-t6', 'Install POS — Kano', 'd3', tunde, 6, 96, _todo),
      ('pos-t7', 'Train Kano staff', 'd3', tunde, 2, 16, _todo),
      ('pos-t8', 'Train-the-trainer', 'd4', sarah, 2, 16, _todo),
      ('pos-t9', 'Support handover', 'd4', sarah, 1, 8, _todo),
    ]),
    milestones: [
      milestone(0, 'Design approved', -33),
      milestone(1, 'Lagos live', -22),
      milestone(2, 'Abuja live', -9),
      milestone(3, 'Kano live', 0),
      milestone(4, 'Programme handover', 3),
    ],
    budget: PlanBudget(
      cap: 10e6,
      remaining: 4.6e6,
      revenue: 13.5e6,
      revenueBasis: 'Contracted',
      entries: [
        for (final (id, kind, amount, label, day) in [
          ('e1', EntryKind.actual, 1.6e6, 'Design & workshops', -34),
          ('e2', EntryKind.actual, 2.9e6, 'Lagos hardware and install', -20),
          ('e3', EntryKind.commitment, 1.2e6, 'Abuja terminals', -9),
        ])
          BudgetEntry(
            id: id,
            kind: kind,
            amount: amount,
            label: label,
            supplier: id == 'e3' ? 'Terminal supplier' : '',
            at: _at(day),
          ),
      ],
    ),
    costBaseline: CostBaseline(
      bac: 10e6,
      approved: _at(-42),
      curve: [
        (_at(-42), 0),
        (_at(-33), 2e6),
        (_at(-22), 4e6),
        (_at(-3), 5e6),
        (_at(10), 8e6),
        (_at(20), 10e6),
      ],
    ),
    risks: [
      ProjectRisk(
        id: 'r1',
        title: 'Terminal shipment delayed at port',
        owner: owner,
        opened: _at(-6),
        impact: 'High',
        next: 'Order spares early; track the shipment weekly',
      ),
      ProjectRisk(
        id: 'r2',
        title: 'Site power unstable in Kano',
        owner: owner,
        opened: _at(-3),
        next: 'Confirm generator backup before install',
      ),
    ],
    gates: [
      for (final (id, name, status, evidence) in [
        (
          'g1',
          'Design gate',
          GateStatus.approved,
          [('Solution design signed', true), ('Security review', true)],
        ),
        (
          'g2',
          'Abuja go-live readiness',
          GateStatus.requested,
          [
            ('Site survey signed', true),
            ('Network test passed', true),
            ('Staff rota approved', false),
          ],
        ),
        (
          'g3',
          'Kano go-live readiness',
          GateStatus.notStarted,
          [
            ('Site survey signed', false),
            ('Generator backup confirmed', false),
          ],
        ),
      ])
        StageGate(
          id: id,
          name: name,
          status: status,
          evidence: [
            for (final (text, done) in evidence) GateEvidence(text, done: done),
          ],
          decidedBy: status == GateStatus.approved ? me : null,
          at: status == GateStatus.approved ? _at(-34) : null,
          requested: status == GateStatus.requested ? _at(-4) : null,
        ),
    ],
    decisions: [
      ProjectDecision(
        id: 'dc1',
        title: 'Approve 4 extra POS terminals for Abuja',
        requested: _at(-6),
        requiredBy: _at(2),
        affects: const ['Abuja live', 'Kano live', 'Programme handover'],
      ),
    ],
    benefits: [
      Benefit({
        'id': 'b1',
        'name': 'Average checkout time',
        'baseline': '4.0 min',
        'target': '2.8 min',
        'owner': me,
        'due': isoDay(_at(87)),
        'status': 'Not yet measured',
      }),
    ],
  );
  _freeze(plan, _at(-42), owner, 10);
  return plan..log(owner, 'Install POS — Abuja: doing');
}
