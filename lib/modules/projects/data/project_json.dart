import '../../../core/network/api_response.dart';
import '../../authentication/domain/account.dart';
import '../domain/plan_json.dart';
import '../domain/project.dart';
import '../domain/project_detail.dart';
import '../domain/project_members.dart';
import '../domain/project_roles.dart';
import '../domain/work_calendar.dart';

/// Reads the `/project` API's project shapes.

/// "First Last" of an API user.
String projectPerson(Object? user) {
  final u = jsonObject(user);
  return '${jsonText(u['first_name'])} ${jsonText(u['last_name'])}'.trim();
}

/// The rows of a plain array, or of a page's `items`.
List<Json> projectRows(Object? body) => switch (body) {
  final List<dynamic> list => jsonRows(list),
  {'items': final List<dynamic> list} => jsonRows(list),
  _ => throw const AccountFailure(NetworkFailureType.invalidResponse),
};

String _id(Json row) =>
    jsonMaybe(row['id']) ??
    (throw const AccountFailure(NetworkFailureType.invalidResponse));

ProjectMember projectMemberFromJson(
  Json m, {
  String? owner,
  String? alternate,
}) {
  final user = jsonObject(m['user']);
  final id = _id(user);
  final manager = id == owner || id == alternate;
  return ProjectMember(
    id: _id(m),
    userId: id,
    name: projectPerson(user),
    detail: jsonText(user['email']),
    photo: jsonMaybe(user['photo']),
    role: id == owner
        ? ProjectMemberRole.pm
        : id == alternate
        ? ProjectMemberRole.alternate
        : ProjectMemberRole.member,
    projectRole: manager ? 'project_manager' : jsonText(m['role'], 'member'),
    title: jsonText(m['title']),
    guest: m['is_guest'] == true,
    assigned: jsonNumber(m['assigned_tasks'])?.toInt() ?? 0,
    completed: jsonNumber(m['completed_tasks'])?.toInt() ?? 0,
    onTime: jsonNumber(m['on_time_rate'])?.toDouble() ?? 0,
  );
}

/// A project as `get-project` and `list-projects` return it.
ProjectInfo projectInfoFromJson(Json p) {
  final owner = jsonObject(p['owner']);
  final alternate = jsonObject(p['alternate_owner']);
  final ownerId = jsonText(owner['id']);
  final alternateId = jsonMaybe(alternate['id']);
  final members = [
    for (final m in jsonRows(p['members']))
      projectMemberFromJson(m, owner: ownerId, alternate: alternateId),
  ];
  return ProjectInfo(
    id: _id(p),
    name: jsonText(p['name']),
    description: jsonText(p['description']),
    color: jsonText(p['color'], '#6658c0'),
    confidential: p['visibility'] == 'confidential',
    start: parseDay(p['start_date']),
    target: parseDay(p['target_date']),
    ownerId: ownerId,
    alternateId: alternateId,
    workspaceId: jsonMaybe(p['workspace_id']),
    members: members,
    myRole: jsonMaybe(p['my_role']),
    permissions: ProjectPermissions.fromJson(p['permissions']),
    invites: [
      for (final i in jsonRows(p['invites']))
        ProjectInvite(
          id: _id(i),
          email: jsonText(i['email']),
          role: jsonText(i['role'], 'member'),
          expiresAt: DateTime.tryParse(jsonText(i['expires_at']))?.toLocal(),
        ),
    ],
    people: {
      for (final m in members) m.userId: m.name,
      if (ownerId.isNotEmpty) ownerId: projectPerson(owner),
      ?alternateId: projectPerson(alternate),
    },
    photos: {
      for (final m in members) m.userId: ?m.photo,
      if (ownerId.isNotEmpty) ownerId: ?jsonMaybe(owner['photo']),
      ?alternateId: ?jsonMaybe(alternate['photo']),
    },
  );
}

/// A project's card, from the API's own figures.
ProjectItem projectItemFromJson(Map<String, dynamic> p) {
  final stats = jsonObject(p['stats']);
  final next = jsonObject(p['next_milestone']);
  final due = parseDay(next['due_date']);
  int percent(Object? v) => jsonNumber(v)?.round() ?? 0;
  return ProjectItem(
    id: _id(p),
    name: jsonText(p['name']),
    health: ProjectHealth.parse(jsonText(p['health'])),
    owner: projectPerson(p['owner']),
    ownerId: jsonText(jsonObject(p['owner'])['id']),
    ownerPhoto: jsonMaybe(jsonObject(p['owner'])['photo']),
    outcome: jsonText(p['description']),
    color: jsonText(p['color']),
    createdAt: DateTime.tryParse(jsonText(p['created_at'])),
    updatedAt: DateTime.tryParse(jsonText(p['updated_at'])),
    progress: percent(stats['progress']),
    accepted: percent(stats['first_time_right_rate']),
    milestone: due == null
        ? null
        : ProjectMilestone(jsonText(next['name']), due),
  );
}
