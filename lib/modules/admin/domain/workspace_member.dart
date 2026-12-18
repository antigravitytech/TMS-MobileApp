enum MemberRole { owner, admin, member }

enum MemberStatus { active, invited, suspended }

/// Someone in the workspace, or a pending invite.
class WorkspaceMember {
  const WorkspaceMember({
    required this.id,
    required this.name,
    required this.email,
    required this.role,
    required this.status,
    this.jobTitle = '',
    this.team = '',
    this.reportsTo = '',
    this.lastActive,
    this.creator = false,
    this.me = false,
    this.userId = '',
    this.teamId = '',
    this.reportsToId = '',
    this.phone = '',
    this.location = '',
    this.photo,
  });

  /// The membership id (or invite id).
  final String id;
  final String name, email, jobTitle, team, reportsTo;

  /// The person's user id, empty in mock data and for invites.
  final String userId;

  /// The primary team's id and the manager's user id, empty when unset or
  /// unknown. Mock data names teams by their name.
  final String teamId, reportsToId;
  final String phone, location;

  /// Their profile photo, when they have one.
  final String? photo;

  /// The id that settings such as attendance exemptions use: the user id,
  /// or the membership id in mock data.
  String get personId => userId.isEmpty ? id : userId;
  final MemberRole role;
  final MemberStatus status;
  final DateTime? lastActive;

  /// The owner who created the workspace; nobody can change their access.
  final bool creator;
  final bool me;

  bool get invite => status == MemberStatus.invited;
  bool get manager => role != MemberRole.member;

  /// Active, not an admin, and with nobody to approve their non-project
  /// tasks, as the web's "Unmapped" filter.
  bool get unmapped =>
      status == MemberStatus.active && !manager && reportsTo.isEmpty;

  WorkspaceMember copyWith({
    MemberRole? role,
    MemberStatus? status,
    String? name,
    String? jobTitle,
    String? team,
    String? teamId,
    String? reportsTo,
    String? reportsToId,
    String? phone,
    String? location,
  }) => WorkspaceMember(
    id: id,
    name: name ?? this.name,
    email: email,
    role: role ?? this.role,
    status: status ?? this.status,
    jobTitle: jobTitle ?? this.jobTitle,
    team: team ?? this.team,
    reportsTo: reportsTo ?? this.reportsTo,
    lastActive: lastActive,
    creator: creator,
    me: me,
    userId: userId,
    teamId: teamId ?? this.teamId,
    reportsToId: reportsToId ?? this.reportsToId,
    phone: phone ?? this.phone,
    location: location ?? this.location,
    photo: photo,
  );
}

typedef MemberInvite = ({
  String firstName,
  String lastName,
  String email,
  String jobTitle,
  MemberRole role,
});

/// The profile an owner or admin can change on a member, as the web's user
/// drawer. A null [teamId] or [reportsToId] clears it.
typedef PersonEdit = ({
  String firstName,
  String lastName,
  String jobTitle,
  String phone,
  String location,
  String? teamId,
  String? reportsToId,
});

enum PersonEditError implements Exception { firstName }

/// [edit] trimmed, or [PersonEditError.firstName] without a first name.
PersonEdit validPersonEdit(PersonEdit edit) {
  final first = edit.firstName.trim();
  if (first.isEmpty) throw PersonEditError.firstName;
  String? id(String? v) => v == null || v.isEmpty ? null : v;
  return (
    firstName: first,
    lastName: edit.lastName.trim(),
    jobTitle: edit.jobTitle.trim(),
    phone: edit.phone.trim(),
    location: edit.location.trim(),
    teamId: id(edit.teamId),
    reportsToId: id(edit.reportsToId),
  );
}
