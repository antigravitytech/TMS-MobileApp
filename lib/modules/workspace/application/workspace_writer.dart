import '../domain/local_workspace.dart';

/// The record changes the generic section screen makes. The local store
/// implements it for preview workspaces; a live workspace's controller
/// implements it over the API.
abstract interface class WorkspaceWriter {
  Future<void> saveRecord(
    String workspaceId,
    WorkspaceRecord record, {
    Iterable<String> alsoAssignTo,
  });

  Future<void> updateRecord(
    String workspaceId,
    String recordId,
    WorkspaceRecord Function(WorkspaceRecord) change,
  );

  Future<void> recordPayment(String workspaceId, String recordId, int amount);

  Future<void> removeRecord(String workspaceId, String recordId);
}

/// A change the server has no endpoint for.
class WorkspaceChangeUnavailable implements Exception {
  const WorkspaceChangeUnavailable();
}
