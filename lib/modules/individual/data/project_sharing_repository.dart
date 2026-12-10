import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/environment.dart';
import '../../../core/network/api_response.dart';
import '../../../core/network/network_calls_repository.dart';
import '../../authentication/domain/account.dart';
import '../../home/application/live_home.dart';
import '../../workspace/application/workspace_writer.dart';
import '../domain/project_sharing.dart';

part 'live_project_sharing_repository.dart';
part 'mock_project_sharing_repository.dart';

final projectSharingRepositoryProvider =
    Provider.autoDispose<ProjectSharingRepository>(
      (ref) => ref.watch(environmentProvider).isLive
          ? LiveProjectSharingRepository(
              ref.watch(networkCallsRepositoryProvider),
              workspace: ref.watch(activeLiveWorkspaceProvider),
            )
          : const MockProjectSharingRepository(),
    );

abstract interface class ProjectSharingRepository {
  /// Clients with at least one shared project, for the Clients list.
  Future<List<ClientCollaborator>> collaborators(String workspaceId);

  /// Everyone on the Collaborators page: members and invited people, with
  /// every project and task shared with them.
  Future<List<Collaborator>> people(String workspaceId);
  Future<List<ShareProject>> projects(String workspaceId);

  /// My tasks, for "Share a project or task".
  Future<List<ShareProject>> tasks(String workspaceId);
  Future<String> workspaceRole(String workspaceId);
  Future<ProjectAccess> access(
    String workspaceId,
    String projectId, {
    ShareTarget type = ShareTarget.project,
  });
  Future<ProjectAccess> update(
    String workspaceId,
    String projectId,
    Map<String, Object?> change, {
    ShareTarget type = ShareTarget.project,
  });
}
