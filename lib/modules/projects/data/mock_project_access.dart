part of 'project_access_repository.dart';

/// The preview's projects can't be deleted or shared by email; the project
/// page hides these actions in mock mode.
class MockProjectAccess implements ProjectAccessRepository {
  const MockProjectAccess();

  @override
  Future<void> delete(String projectId) async {}
  @override
  Future<List<ProjectInvite>> invites(String projectId) async => const [];
  @override
  Future<String> invite(String projectId, String email, String role) async =>
      '';
  @override
  Future<void> cancel(String projectId, ProjectInvite invite) async {}
  @override
  Future<String> resend(String projectId, ProjectInvite invite) async => '';
}
