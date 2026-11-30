import '../../workspace/domain/local_workspace.dart';
import '../../workspace/domain/workspace_kind.dart';
import '../domain/admin.dart';
import 'mock_admin_repository.dart';

const _questions = [
  RoutineField(label: 'What did you finish today?'),
  RoutineField(label: "What's next?"),
  RoutineField(
    label: 'Anything blocking you?',
    type: RoutineFieldType.short,
    required: false,
  ),
];

String _email(String name, String domain) =>
    '${name.toLowerCase().replaceAll(RegExp(r'[^a-z ]'), '').trim().replaceAll(RegExp(r'\s+'), '.')}@$domain';

DateTime _ago(Duration d) => DateTime.now().subtract(d);

/// The Acme Group preview, as in the web prototype.
MockAdminData businessSeed(String me) {
  WorkspaceMember person(
    String name,
    String job, {
    MemberRole role = MemberRole.member,
    String team = 'Tech Team',
    String reportsTo = 'Chioma Okafor',
    int hoursAgo = 7,
  }) => WorkspaceMember(
    id: 'm-${name.split(' ').first.toLowerCase()}',
    name: name,
    email: _email(name, 'acmegroup.com'),
    role: role,
    status: MemberStatus.active,
    jobTitle: job,
    team: team,
    reportsTo: reportsTo,
    lastActive: _ago(Duration(hours: hoursAgo)),
    me: name == me,
  );
  return MockAdminData(
    [
      WorkspaceMember(
        id: 'm-ibrahim',
        name: 'Ibrahim Musa',
        email: 'ibrahim@acmegroup.com',
        role: MemberRole.owner,
        status: MemberStatus.active,
        jobTitle: 'Operations Director',
        lastActive: _ago(const Duration(minutes: 3)),
        creator: true,
        me: me == 'Ibrahim Musa',
      ),
      person(
        'Chioma Okafor',
        'Tech Lead',
        role: me == 'Chioma Okafor' ? MemberRole.admin : MemberRole.member,
        reportsTo: 'Ibrahim Musa',
        hoursAgo: 0,
      ),
      person('Tunde Bakare', 'Backend Engineer'),
      person('Amaka Eze', 'Frontend Engineer'),
      person('David Mensah', 'QA Engineer'),
      person('Sarah Johnson', 'Product Designer'),
      person(
        'Ngozi Adeyemi',
        'Compliance Lead',
        team: 'Compliance',
        reportsTo: 'Ibrahim Musa',
        hoursAgo: 23,
      ),
      const WorkspaceMember(
        id: 'm-zainab',
        name: 'Zainab Bello',
        email: 'zainab@acmegroup.com',
        role: MemberRole.member,
        status: MemberStatus.invited,
        reportsTo: 'Ibrahim Musa',
      ),
    ],
    [
      const Routine(
        id: 'r0',
        title: 'Daily Status Update',
        scope: RoutineScope.team,
        teamId: 'Tech Team',
        teamName: 'Tech Team',
        memberCount: 5,
        completionRate: 92,
        fields: _questions,
      ),
      const Routine(
        id: 'r1',
        title: 'Daily stand-up notes',
        kind: RoutineKind.task,
        scope: RoutineScope.team,
        teamId: 'Tech Team',
        teamName: 'Tech Team',
        managerReview: false,
        memberCount: 5,
        completionRate: 92,
      ),
      const Routine(
        id: 'r2',
        title: 'Weekly evidence log',
        kind: RoutineKind.task,
        scope: RoutineScope.team,
        teamId: 'Compliance',
        teamName: 'Compliance',
        frequency: RoutineFrequency.weekly,
        weekday: 'Friday',
        dueTime: '12:00',
        managerReview: false,
        memberCount: 3,
        completionRate: 88,
      ),
      const Routine(
        id: 'r3',
        title: 'Monthly access review',
        kind: RoutineKind.task,
        scope: RoutineScope.person,
        userId: 'm-ngozi',
        userName: 'Ngozi Adeyemi',
        frequency: RoutineFrequency.monthly,
        weekday: 'Monday',
        dueTime: '09:00',
        priority: 'high',
        managerReview: false,
        memberCount: 1,
        completionRate: 100,
      ),
    ],
    const WorkspaceSettings(name: 'Acme Group', industry: 'Financial services'),
  );
}

/// Household members or the space's people, with me as the owner.
MockAdminData localSeed(LocalWorkspace space, String previewMe) {
  final family = space.kind == WorkspaceKind.family;
  final household = space.items(WorkspaceSection.household).toList();
  final head = household
      .where((m) => m.fields['householdRole'] == 'head')
      .firstOrNull
      ?.title;
  final me = head ?? previewMe;
  const directories = {
    WorkspaceSection.directory,
    WorkspaceSection.congregation,
    WorkspaceSection.attendance,
    WorkspaceSection.clients,
  };
  final others = family
      ? [
          for (final m in household)
            if (m.title != me) m,
        ]
      : [
          for (final r in space.records)
            if (directories.contains(r.section)) r,
        ].take(6).toList();
  final members = [
    WorkspaceMember(
      id: 'm-me',
      name: me,
      email: _email(me, 'example.ng'),
      role: MemberRole.owner,
      status: MemberStatus.active,
      lastActive: DateTime.now(),
      creator: true,
      me: true,
    ),
    for (final (i, r) in others.indexed)
      WorkspaceMember(
        id: 'm-${r.id}',
        name: r.title,
        email: _email(r.title, 'example.ng'),
        role: r.fields['householdRole'] == 'coHead'
            ? MemberRole.admin
            : MemberRole.member,
        status: MemberStatus.active,
        jobTitle: r.group,
        reportsTo: me,
        lastActive: _ago(Duration(hours: 2 + i * 5)),
      ),
  ];
  final task = switch (space.kind) {
    WorkspaceKind.family => 'Tidy your room',
    WorkspaceKind.church => 'Prepare the Sunday rota',
    WorkspaceKind.estate => 'Check the gate log',
    WorkspaceKind.event => 'Follow up with vendors',
    WorkspaceKind.alumni => 'Send the dues reminder',
    WorkspaceKind.committee => 'Circulate the minutes',
    WorkspaceKind.club => 'Check the kit',
    _ => 'Send the weekly invoice reminders',
  };
  return MockAdminData(
    members,
    [
      Routine(
        id: 'r0',
        title: family ? 'Evening check-in' : 'Weekly update',
        frequency: family ? RoutineFrequency.daily : RoutineFrequency.weekly,
        weekday: family ? null : 'Friday',
        dueTime: family ? '20:00' : '18:00',
        memberCount: members.length,
        completionRate: 86,
        fields: _questions,
      ),
      Routine(
        id: 'r1',
        title: task,
        kind: RoutineKind.task,
        frequency: family ? RoutineFrequency.daily : RoutineFrequency.weekly,
        weekday: family ? null : 'Monday',
        dueTime: family ? '19:00' : '10:00',
        managerReview: false,
        memberCount: members.length,
        completionRate: 78,
      ),
    ],
    WorkspaceSettings(
      name: space.name,
      start: family ? '07:00' : '09:00',
      end: family ? '21:00' : '17:00',
      days: family
          ? const {'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'}
          : const {'Mon', 'Tue', 'Wed', 'Thu', 'Fri'},
    ),
  );
}
