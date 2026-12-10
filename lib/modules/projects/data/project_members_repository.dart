import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/environment.dart';
import '../../../core/network/api_response.dart';
import '../../../core/network/network_calls_repository.dart';
import '../../authentication/domain/account.dart';
import '../../home/application/live_home.dart';
import '../../workspace/application/workspace_preview.dart';
import '../domain/project.dart';
import '../domain/project_members.dart';
import '../domain/project_plan.dart';
import 'project_detail_repository.dart';
import 'projects_repository.dart';

part 'live_project_members_repository.dart';
part 'mock_project_members_repository.dart';

final projectMembersRepositoryProvider = Provider<ProjectMembersRepository>((
  ref,
) {
  if (ref.watch(environmentProvider).isLive) {
    return LiveProjectMembersRepository(
      ref.watch(networkCallsRepositoryProvider),
      workspace: ref.watch(activeLiveWorkspaceProvider),
    );
  }
  final preview = ref.read(workspacePreviewProvider);
  return MockProjectMembersRepository(
    ref.watch(projectsRepositoryProvider),
    me: '${preview.firstName} ${preview.lastName}',
    plans: ref.watch(mockProjectPlansProvider),
    store: ref.watch(_mockTeamsProvider),
  );
});

/// Preview memberships, kept for the app session.
final _mockTeamsProvider = Provider<Map<String, List<ProjectMember>>>(
  (_) => {},
);

/// Who is on a project, and adding or removing them.
abstract class ProjectMembersRepository {
  Future<ProjectTeam> load(String projectId);

  /// Adds an active workspace member and returns the new membership.
  Future<ProjectMember> add(String projectId, ProjectCandidate person);

  /// Removes a membership. The PM and alternate PM can't be removed.
  Future<void> remove(String projectId, ProjectMember member);

  /// Gives [member] the project role [role] and returns the membership.
  Future<ProjectMember> setRole(
    String projectId,
    ProjectMember member,
    String role,
  );

  /// Active workspace members, me included, for picking owners and roles.
  Future<List<ProjectCandidate>> workspacePeople();
}
