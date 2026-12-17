part of 'mock_project_seeds.dart';

ProjectPlan _hiring(ProjectItem project) {
  final me = project.owner;
  const sarah = 'Sarah Johnson';
  final plan = ProjectPlan(
    projectId: project.id,
    mode: 'Intermediate',
    outcome: 'Three people hired and ready to start next quarter',
    acceptOwner: me,
    start: _at(-15),
    automations: _rules(['01', '06', '02', '03', '04', '05', '08']),
    deliverables: [
      _item(
        'h0',
        'Role profiles signed',
        sarah,
        me,
        DeliverableState.accepted,
        .5e6,
      ),
      _item(
        'h1',
        'Shortlist agreed',
        'Tunde Bakare',
        me,
        DeliverableState.submitted,
        1.5e6,
      ),
      _item(
        'h2',
        'Offers accepted',
        'David Mensah',
        me,
        DeliverableState.notStarted,
        2e6,
      ),
    ],
    tasks: _chain(_at(-15), [
      ('hr-t0', 'Write role profiles', 'h0', sarah, 3, 18, _done),
      ('hr-t1', 'Post the adverts', 'h1', sarah, 2, 10, _done),
      ('hr-t2', 'Screen applications', 'h1', 'Tunde Bakare', 6, 120, _doing),
      ('hr-t3', 'Run interviews', 'h2', 'David Mensah', 5, 40, _todo),
      ('hr-t4', 'Send offers', 'h2', me, 2, 8, _todo),
    ]),
    milestones: [
      for (final (id, name, day, d) in [
        ('hr-m0', 'Shortlist ready', 1, 'h1'),
        ('hr-m1', 'Offers out', 12, 'h2'),
      ])
        PlanMilestone(id: id, name: name, date: _at(day), deliverables: [d]),
    ],
    budget: PlanBudget(
      cap: 4.5e6,
      remaining: 2.7e6,
      entries: [
        for (final (id, kind, amount, label, against, invoice, day) in [
          (
            'he1',
            EntryKind.actual,
            300e3,
            'Job board adverts',
            null,
            null,
            -12,
          ),
          (
            'he2',
            EntryKind.actual,
            720e3,
            'Recruiter fee (part)',
            null,
            'INV-1042',
            -6,
          ),
          (
            'he3',
            EntryKind.commitment,
            180e3,
            'Assessment platform — 12 months',
            null,
            null,
            -10,
          ),
          (
            'he4',
            EntryKind.actual,
            120e3,
            'Assessment platform invoice',
            'he3',
            'INV-1057',
            -4,
          ),
        ])
          BudgetEntry(
            id: id,
            kind: kind,
            amount: amount,
            label: label,
            consumes: against,
            externalId: invoice,
            at: _at(day),
          ),
      ],
    ),
    changes: [
      ScopeChange(
        id: 'c1',
        title: 'Add a graduate trainee role',
        by: sarah,
        at: _at(-2),
        days: 3,
        cost: 250e3,
        deliverables: const ['Graduate trainee hired'],
        milestones: const ['Offers out'],
        approvers: [me],
      ),
    ],
  );
  _freeze(plan, _at(-15), me, 3);
  return plan..log(sarah, 'Change requested: Add a graduate trainee role');
}
