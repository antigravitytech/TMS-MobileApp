part of 'project_sharing_repository.dart';

class MockProjectSharingRepository implements ProjectSharingRepository {
  const MockProjectSharingRepository();

  @override
  Future<List<ClientCollaborator>> collaborators(String workspaceId) async =>
      const [];

  @override
  Future<List<Collaborator>> people(String workspaceId) async => const [];

  @override
  Future<List<ShareProject>> projects(String workspaceId) async => const [];

  @override
  Future<List<ShareProject>> tasks(String workspaceId) async => const [];

  @override
  Future<String> workspaceRole(String workspaceId) async => 'member';

  @override
  Future<ProjectAccess> access(
    String workspaceId,
    String projectId, {
    ShareTarget type = ShareTarget.project,
  }) async => throw const WorkspaceChangeUnavailable();

  @override
  Future<ProjectAccess> update(
    String workspaceId,
    String projectId,
    Map<String, Object?> change, {
    ShareTarget type = ShareTarget.project,
  }) async => throw const WorkspaceChangeUnavailable();
}
