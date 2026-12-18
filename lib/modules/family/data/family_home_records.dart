import '../../home/data/live_dashboard_data.dart';
import '../../home/data/live_space_projection.dart' show dashboardKobo;
import '../../workspace/domain/local_workspace.dart';
import '../../workspace/domain/workspace_kind.dart';

/// App members first (owner as head, admins as co-heads, members as
/// children), then setup people who aren't app users.
List<WorkspaceRecord> familyHouseholdRecords(
  Object? payload,
  Object? workspace,
) {
  final members = switch (payload) {
    final List list => list,
    final Map map => map['items'] as List,
    _ => throw const FormatException(),
  };
  final people = <WorkspaceRecord>[
    for (final m in members.cast<DashboardJson>())
      if (m['user'] case final DashboardJson user
          when user['id'] is String && (user['id'] as String).isNotEmpty)
        WorkspaceRecord(
          id: 'member-${user['id']}',
          section: WorkspaceSection.household,
          title: _memberName(user),
          points: 0,
          fields: {
            'householdRole': switch (m['role']) {
              'owner' => 'head',
              'admin' => 'cohead',
              _ => 'child',
            },
            'userId': user['id'] as String,
            'photo': ?dashboardPhoto(user),
          },
        ),
  ];
  final known = {for (final p in people) p.title};
  final setup = dashboardObject(dashboardObject(workspace)['setup']);
  for (final (i, m) in dashboardRows(setup['members']).indexed) {
    final name = dashboardText(m['name']);
    if (name.isEmpty || known.contains(name)) continue;
    people.add(
      WorkspaceRecord(
        id: 'setup-$i',
        section: WorkspaceSection.household,
        title: name,
        points: 0,
        fields: {
          'householdRole': switch (m['type']) {
            'co_head' => 'cohead',
            'child' => 'child',
            'domestic_staff' => 'cook',
            'security' => 'security',
            'driver' => 'driver',
            _ => 'relative',
          },
        },
      ),
    );
  }
  return people;
}

/// An errand: who runs it, cash given and spent, and whether the change
/// came back (the row is closed).
WorkspaceRecord familyErrandRecord(DashboardJson e) {
  final state = dashboardText(e['state'], dashboardText(e['status']));
  final closed = const {'closed', 'done', 'received'}.contains(state);
  return WorkspaceRecord(
    id: e['id'] as String,
    section: WorkspaceSection.errands,
    title: dashboardText(e['title']),
    person: dashboardText(e['who']),
    amount: dashboardKobo(e['issued']),
    paid: dashboardKobo(e['spent']),
    points: 0,
    flagged: closed,
    status: closed ? WorkspaceStatus.done : WorkspaceStatus.todo,
    fields: {
      if (closed) 'changeReceived': 'true',
      if (e['spent'] != null) 'spentRecorded': 'true',
    },
  );
}

/// The newest visitor waiting at the gate.
WorkspaceRecord familyVisitorRecord(DashboardJson v) => WorkspaceRecord(
  id: v['id'] as String,
  section: WorkspaceSection.visitors,
  title: dashboardText(v['name']),
  date: DateTime.tryParse(dashboardText(v['at']))?.toLocal(),
  points: 0,
  status: switch (v['state']) {
    'allowed' => WorkspaceStatus.confirmed,
    'wait' => WorkspaceStatus.declined,
    _ => WorkspaceStatus.pending,
  },
  fields: {
    if (dashboardText(v['logged_by']) case final by when by.isNotEmpty)
      'loggedBy': by,
  },
);

String _memberName(DashboardJson user) {
  final name = [user['first_name'], user['last_name']]
      .whereType<String>()
      .map((part) => part.trim())
      .where((part) => part.isNotEmpty)
      .join(' ');
  return name.isEmpty ? dashboardText(user['email']) : name;
}
