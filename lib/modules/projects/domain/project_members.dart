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

  bool get removable => role == ProjectMemberRole.member;

  String get initials => name
      .split(RegExp(r'\s+'))
      .where((w) => w.isNotEmpty)
      .take(2)
      .map((w) => w.substring(0, 1).toUpperCase())
      .join();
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
