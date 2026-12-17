import '../domain/plan_schedule.dart';
import '../domain/project.dart';
import '../domain/project_detail.dart';
import '../domain/project_members.dart';
import '../domain/project_plan.dart';
import '../domain/work_calendar.dart';

part 'mock_project_seeds_hiring.dart';
part 'mock_project_seeds_large.dart';

/// The preview workspace's people, by name, with what they do. A name is
/// also the person's id here.
const mockProjectPeople = {
  'Sarah Johnson': 'Product designer',
  'Tunde Bakare': 'Backend engineer',
  'Amaka Eze': 'QA lead',
  'David Mensah': 'Frontend engineer',
  'Ngozi Adeyemi': 'Data analyst',
  'Kemi Oladipo': 'Customer success',
  'Musa Danjuma': 'Finance',
  'Femi Akande': 'DevOps engineer',
};

DateTime _at(int days) => addDays(today(), days);

/// The prototype's projects. Their figures come from their plans.
List<ProjectItem> mockProjects(String me) => [
  for (final (id, name, owner, mode, age) in [
    ('mock-portal', 'Customer Portal Revamp', me, 'Simple', 30),
    (
      'mock-pos',
      'POS rollout — Lagos, Abuja, Kano',
      'Ibrahim Musa',
      'Advanced',
      45,
    ),
    ('mock-app', 'Mobile App Launch', me, 'Simple', 28),
    ('mock-hiring', 'Q4 hiring plan', me, 'Intermediate', 20),
  ])
    ProjectItem(
      id: id,
      name: name,
      health: ProjectHealth.onTrack,
      owner: owner,
      mode: mode,
      createdAt: _at(-age),
      updatedAt: today(),
    ),
];

ProjectMember mockMember(
  String project,
  String name, {
  required String owner,
  String role = 'member',
  String title = '',
}) => ProjectMember(
  id: 'm-$project-$name',
  userId: name,
  name: name,
  detail: mockProjectPeople[name] ?? '',
  role: name == owner ? ProjectMemberRole.pm : ProjectMemberRole.member,
  projectRole: name == owner ? 'project_manager' : role,
  title: title,
);

/// [item]'s plan and people for the preview. Everything can be tried out,
/// so the signed-in person runs the workspace.
ProjectDetail seedProject(ProjectItem item, String me) {
  final owner = item.owner;
  final roles = item.mode == 'Advanced'
      ? const {'Musa Danjuma': 'finance', 'Tunde Bakare': 'team_lead'}
      : const <String, String>{};
  final names = {
    owner,
    me,
    ...['Sarah Johnson', 'Tunde Bakare', 'Amaka Eze', 'David Mensah'],
    ...roles.keys,
  };
  final plan = switch (item.id) {
    'mock-pos' => _pos(item, me),
    'mock-hiring' => _hiring(item),
    _ => _simple(item),
  };
  return ProjectDetail(
    me: me,
    admin: true,
    plan: plan,
    info: ProjectInfo(
      id: item.id,
      name: item.name,
      description: plan.outcome,
      color: switch (item.id) {
        'mock-pos' => '#1fa597',
        'mock-hiring' => '#c98a12',
        'mock-app' => '#4f8fd8',
        _ => '#6658c0',
      },
      start: plan.start,
      target: _at(30),
      ownerId: owner,
      people: {for (final n in names) n: n},
      members: [
        for (final n in names)
          mockMember(
            item.id,
            n,
            owner: owner,
            role: n == me ? 'project_manager' : roles[n] ?? 'member',
          ),
      ],
    ),
  );
}

/// The portal, the mobile app, and any other project without a plan of its
/// own, such as a gig kept on the device.
ProjectPlan _simple(ProjectItem project) {
  final owner = project.owner;
  const team = ['Sarah Johnson', 'Tunde Bakare', 'Amaka Eze', 'David Mensah'];
  final portal = project.id == 'mock-portal';
  final names = portal
      ? ['Discovery', 'Checkout v2', 'Payments', 'Launch']
      : ['Scope agreed', 'First release', 'Handover'];
  final deliverables = [
    for (final (i, name) in names.indexed)
      Deliverable(
        id: 'd$i',
        name: name,
        owner: i == 0 || owner == team[i] ? owner : team[i],
        reviewer: owner,
        accept: i == 0 ? 'Signed off by the sponsor' : '',
        state: switch (i) {
          0 =>
            portal ? DeliverableState.notRecorded : DeliverableState.accepted,
          1 || 2 when portal => DeliverableState.submitted,
          1 => DeliverableState.inProgress,
          _ => DeliverableState.notStarted,
        },
        submittedBy: portal && (i == 1 || i == 2) ? team[i] : null,
        submittedAt: portal && (i == 1 || i == 2) ? _at(-i) : null,
        acceptedVersion: i == 0 && !portal ? 1 : null,
        acceptedBy: i == 0 && !portal ? owner : null,
        acceptedAt: i == 0 && !portal ? _at(-10) : null,
        due: _at(portal ? [-27, 5, 12, 20][i] : [-10, 6, 18][i]),
      ),
  ];
  final tasks = portal
      ? [
          ('Portal information architecture map', 0, 0, -26, 1),
          ('Password reset emails', 0, 1, -8, 1),
          ('Design tokens audit', 0, 2, -10, 1),
          ('Session timeout handling', 0, 1, -6, 3),
          ('Accessibility pass on forms', 1, 2, -2, 3),
          ('Error states for portal forms', 1, 2, 0, 2),
          ('Onboarding flow usability test', 1, 0, 1, 2),
          ('Regression test plan for portal', 1, 3, -1, 2),
          ('Checkout screens to approved mockup', 1, 2, -1, 3),
          ('Refactor auth middleware', 2, 1, -3, 1),
          ('Payment webhook retry handler', 2, 1, 1, 2),
        ]
      : [
          ('Agree the scope', 0, 0, -14, 3),
          ('Build the first version', 1, 1, -2, 6),
          ('Test with users', 1, 2, 3, 3),
          ('Write the handover notes', 2, 3, 12, 2),
        ];
  final plan = ProjectPlan(
    projectId: project.id,
    mode: project.mode ?? 'Simple',
    outcome: project.name,
    brief: 'Deliver ${project.name} on the promised dates.',
    acceptOwner: owner,
    start: _at(-30),
    migrated: portal,
    automations: {
      for (final rule in ['01', '06', '02', '03', '04']) 'AUTO-$rule': true,
    },
    deliverables: deliverables,
    tasks: [
      for (final (i, (title, d, person, start, days)) in tasks.indexed)
        PlanTask(
          id: 'mock-${project.id}-t$i',
          title: title,
          deliverable: 'd$d',
          owner: team[person],
          start: _at(start),
          duration: days,
          effort: days * 6,
          state: d == 0
              ? PlanTaskState.done
              : start < 0
              ? PlanTaskState.doing
              : PlanTaskState.todo,
        ),
    ],
    milestones: [
      for (final d in deliverables)
        PlanMilestone(
          id: 'm-${d.id}',
          name: d.name,
          date: d.due,
          deliverables: [d.id],
        ),
    ],
  );
  return portal
      ? (plan..log(
          'system',
          'Migrated to the new project engine: done work kept, acceptance '
              'marked “not recorded”, no baseline invented',
        ))
      : (plan..log(owner, 'Project created'));
}
