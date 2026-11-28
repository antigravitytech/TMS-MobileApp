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
  Future<List<ClientCollaborator>> collaborators(String workspaceId);
  Future<List<ShareProject>> projects(String workspaceId);
  Future<String> workspaceRole(String workspaceId);
  Future<ProjectAccess> access(String workspaceId, String projectId);
  Future<ProjectAccess> update(
    String workspaceId,
    String projectId,
    Map<String, Object?> change,
  );
}
