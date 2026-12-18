/// How someone belongs to a project. The PM and alternate PM are always
/// members and can't be removed until they're reassigned.
enum ProjectMemberRole { pm, alternate, member }

/// A project membership, as on the web app's Members tab.
class ProjectMember {
  const ProjectMember({
    required this.id,
    required this.userId,
    required this.name,
    this.detail = '',
    this.role = ProjectMemberRole.member,
    this.assigned = 0,
    this.completed = 0,
    this.onTime = 0,
    this.projectRole = 'member',
    this.title = '',
    this.guest = false,
    this.photo,
  });

  /// The membership id, used to remove it.
  final String id;
  final String userId, name;

  /// An email address or job title.
  final String detail;
  final ProjectMemberRole role;

  /// Project tasks assigned to them, and how many of those are done.
  final int assigned, completed;

  /// Percent of completed tasks finished on time.
  final double onTime;

  /// Their project role, as the API names it: `project_manager`,
  /// `sponsor`, `reviewer`, `team_lead`, `finance`, `member` or `viewer`.
  final String projectRole;

  /// What they do on this project, such as "Site engineer".
  final String title;

  /// From outside the workspace: they see this project only.
  final bool guest;

  /// Their profile photo, when they have one.
  final String? photo;

  bool get removable => role == ProjectMemberRole.member;

  /// The owner is always a project manager; everyone else's role can change.
  bool get roleChangeable => role != ProjectMemberRole.pm;

  ProjectMember withTitle(String to) => ProjectMember(
    id: id,
    userId: userId,
    name: name,
    detail: detail,
    role: role,
    assigned: assigned,
    completed: completed,
    onTime: onTime,
    projectRole: projectRole,
    title: to,
    photo: photo,
    guest: guest,
  );

  ProjectMember withRole(String to) => ProjectMember(
    id: id,
    userId: userId,
    name: name,
    detail: detail,
    // An alternate PM moved to another role stops being the alternate.
    role: role == ProjectMemberRole.alternate && to != 'project_manager'
        ? ProjectMemberRole.member
        : role,
    assigned: assigned,
    completed: completed,
    onTime: onTime,
    projectRole: to,
    title: title,
    guest: guest,
  );

  String get initials => name
      .split(RegExp(r'\s+'))
      .where((w) => w.isNotEmpty)
      .take(2)
      .map((w) => w.substring(0, 1).toUpperCase())
      .join();
}

/// An active workspace member who could join the project.
typedef ProjectCandidate = ({
  String id,
  String name,
  String detail,
  String? photo,
});

/// Someone invited to the project by email who hasn't answered yet.
class ProjectInvite {
  const ProjectInvite({
    required this.id,
    required this.email,
    this.role = 'member',
    this.expiresAt,
  });

  final String id, email;

  /// The project role they'll have, as the API names it.
  final String role;
  final DateTime? expiresAt;
}

/// An invitation waiting for my answer, from any workspace.
typedef MyProjectInvite = ({
  String token,
  String project,
  String color,
  String workspace,
  String from,
  String role,
});

/// The project joined, and the workspace it belongs to.
typedef JoinedProject = ({String projectId, String workspaceId});
