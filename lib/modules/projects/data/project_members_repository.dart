import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/environment.dart';
import '../../../core/network/network_calls_repository.dart';
import '../../home/application/live_home.dart';
import '../../workspace/application/workspace_preview.dart';
import '../domain/project_members.dart';
import 'live_project_members_repository.dart';
import 'mock_project_members_repository.dart';
import 'project_detail_repository.dart';
import 'projects_repository.dart';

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
  );
});

/// The people on a project, the people invited to it, and my own
/// invitations. A project is read with its members and invitations, so it
/// is reloaded after a change here.
abstract interface class ProjectMembersRepository {
  /// Active workspace members, me included, for picking people. Guests
  /// belong to their own projects only, so they aren't offered.
  Future<List<ProjectCandidate>> workspacePeople();

  Future<void> add(
    String projectId,
    String userId, {
    required String role,
    String title = '',
  });

  /// Changes a member's role or title. An empty [title] clears it.
  Future<void> update(
    String projectId,
    ProjectMember member, {
    String? role,
    String? title,
  });

  /// Removes a membership. Their open work must be handed over first.
  Future<void> remove(String projectId, ProjectMember member);

  /// Emails an invitation with [role] and answers with its link.
  Future<String> invite(String projectId, String email, String role);
  Future<void> cancelInvite(String projectId, ProjectInvite invite);

  /// Sends the email again and answers with a fresh link.
  Future<String> resendInvite(String projectId, ProjectInvite invite);

  /// Invitations waiting for my answer, from any workspace.
  Future<List<MyProjectInvite>> myInvites();
  Future<JoinedProject?> answer(MyProjectInvite invite, {required bool accept});

  /// Deletes a project and its tasks.
  Future<void> deleteProject(String projectId);
}
