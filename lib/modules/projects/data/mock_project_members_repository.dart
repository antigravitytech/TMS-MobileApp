import '../../../core/network/api_response.dart';
import '../../authentication/domain/account.dart';
import '../domain/project_detail.dart';
import '../domain/project_members.dart';
import 'mock_project_seeds.dart';
import 'project_members_repository.dart';
import 'projects_repository.dart';

/// Keeps each preview project's people with its saved plan, so they show up
/// in the plan's pickers. Makes no network requests.
class MockProjectMembersRepository implements ProjectMembersRepository {
  MockProjectMembersRepository(
    this._projects, {
    required this.me,
    required this.plans,
  });

  final ProjectsRepository _projects;

  /// The preview user's name, which is also their id here.
  final String me;

  /// The preview's projects with their plans, by id.
  final Map<String, ProjectDetail> plans;

  Future<void> _change(
    String projectId,
    ProjectInfo Function(ProjectInfo info) change,
  ) async {
    if (!plans.containsKey(projectId)) await _projects.list();
    final project = plans[projectId];
    if (project == null) throw StateError('No project $projectId');
    plans[projectId] = project.withInfo(change(project.info));
  }

  @override
  Future<List<ProjectCandidate>> workspacePeople() async => [
    (id: me, name: me, detail: '', photo: null),
    for (final MapEntry(key: name, value: job) in mockProjectPeople.entries)
      if (name != me) (id: name, name: name, detail: job, photo: null),
  ];

  @override
  Future<void> add(
    String projectId,
    String userId, {
    required String role,
    String title = '',
  }) => _change(projectId, (info) {
    if (info.members.any((m) => m.userId == userId)) {
      throw const AccountFailure(NetworkFailureType.conflict);
    }
    return info.copyWith(
      people: {...info.people, userId: userId},
      members: [
        ...info.members,
        mockMember(
          projectId,
          userId,
          owner: info.ownerId,
          role: role,
          title: title,
        ),
      ],
    );
  });

  @override
  Future<void> update(
    String projectId,
    ProjectMember member, {
    String? role,
    String? title,
  }) => _change(
    projectId,
    (info) => info.copyWith(
      alternateId:
          member.userId == info.alternateId &&
              role != null &&
              role != 'project_manager'
          ? () => null
          : null,
      members: [
        for (final m in info.members)
          m.id == member.id
              ? m.withRole(role ?? m.projectRole).withTitle(title ?? m.title)
              : m,
      ],
    ),
  );

  @override
  Future<void> remove(String projectId, ProjectMember member) =>
      _change(projectId, (info) {
        if (member.userId == info.ownerId) {
          throw const AccountFailure(NetworkFailureType.conflict);
        }
        return info.copyWith(
          members: [
            for (final m in info.members)
              if (m.id != member.id) m,
          ],
        );
      });

  @override
  Future<String> invite(String projectId, String email, String role) async {
    final address = email.trim().toLowerCase();
    await _change(projectId, (info) {
      if (info.invites.any((i) => i.email == address)) {
        throw const AccountFailure(NetworkFailureType.conflict);
      }
      return info.copyWith(
        invites: [
          ...info.invites,
          ProjectInvite(
            id: 'invite-$address',
            email: address,
            role: role,
            expiresAt: DateTime.now().add(const Duration(days: 7)),
          ),
        ],
      );
    });
    return '';
  }

  @override
  Future<void> cancelInvite(String projectId, ProjectInvite invite) => _change(
    projectId,
    (info) => info.copyWith(
      invites: [
        for (final i in info.invites)
          if (i.id != invite.id) i,
      ],
    ),
  );

  @override
  Future<String> resendInvite(String projectId, ProjectInvite invite) async =>
      '';

  @override
  Future<List<MyProjectInvite>> myInvites() async => const [];

  @override
  Future<JoinedProject?> answer(
    MyProjectInvite invite, {
    required bool accept,
  }) async => null;

  @override
  Future<void> deleteProject(String projectId) async {
    final projects = _projects;
    if (projects is MockProjectsRepository) projects.remove(projectId);
  }
}
