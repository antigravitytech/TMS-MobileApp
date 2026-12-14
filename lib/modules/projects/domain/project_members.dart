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

  bool get removable => role == ProjectMemberRole.member;

  /// The owner is always a project manager; everyone else's role can change.
  bool get roleChangeable => role != ProjectMemberRole.pm;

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
  );

  String get initials => name
      .split(RegExp(r'\s+'))
      .where((w) => w.isNotEmpty)
      .take(2)
      .map((w) => w.substring(0, 1).toUpperCase())
      .join();
}

/// The roles a project in [mode] offers, as on the web. More detailed
/// modes add more; someone keeps a role the mode no longer lists.
List<String> projectRolesFor(String mode, [String? current]) {
  final roles = switch (mode) {
    'Advanced' => const [
      'project_manager',
      'sponsor',
      'reviewer',
      'team_lead',
      'finance',
      'member',
      'viewer',
    ],
    'Intermediate' => const [
      'project_manager',
      'reviewer',
      'team_lead',
      'member',
      'viewer',
    ],
    _ => const ['project_manager', 'member', 'viewer'],
  };
  return current == null || roles.contains(current)
      ? roles
      : [...roles, current];
}

/// An active workspace member who could join the project.
typedef ProjectCandidate = ({String id, String name, String detail});

/// The project's members and who else in the workspace can be added.
class ProjectTeam {
  const ProjectTeam({required this.members, required this.candidates});
  final List<ProjectMember> members;
  final List<ProjectCandidate> candidates;

  /// Workspace members not already on the project.
  List<ProjectCandidate> get available {
    final on = {for (final m in members) m.userId};
    return [
      for (final c in candidates)
        if (!on.contains(c.id)) c,
    ];
  }
}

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
