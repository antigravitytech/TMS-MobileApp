import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/environment.dart';
import '../../../core/network/api_response.dart';
import '../../../core/network/network_calls_repository.dart';
import '../../authentication/domain/account.dart';
import '../../home/application/live_home.dart';
import '../../home/data/live_home_repository.dart';
import '../../home/data/live_space_projection.dart';
import '../../workspace/application/local_workspaces.dart';
import '../../workspace/domain/local_workspace.dart';
import '../../workspace/domain/workspace_kind.dart';

part 'live_individual_space_repository.dart';
part 'mock_individual_space_repository.dart';

final individualSpaceRepositoryProvider = Provider<IndividualSpaceRepository>((
  ref,
) {
  if (!ref.watch(environmentProvider).isLive) {
    return MockIndividualSpaceRepository(
      ref.read(localWorkspacesProvider.notifier),
      // The current copy, so a background reload doesn't hold up a read.
      () async =>
          ref.read(localWorkspacesProvider).value ??
          await ref.read(localWorkspacesProvider.future),
    );
  }
  return LiveIndividualSpaceRepository(
    ref.watch(networkCallsRepositoryProvider),
    workspace: ref.watch(activeLiveWorkspaceProvider),
  );
});

/// The Individual sections the server stores as space modules, by API key.
/// Gigs (`GigsRepository`) and Tasks come from the Projects and Tasks APIs.
const individualSpaceModules = {
  WorkspaceSection.clients: 'clients',
  WorkspaceSection.invoices: 'invoices',
  WorkspaceSection.time: 'time',
  WorkspaceSection.proposals: 'proposals',
};

/// One Individual workspace: its records, and the changes every section
/// makes to them. Each change returns the whole updated workspace, so no
/// section reloads after writing.
abstract class IndividualSpaceRepository {
  Future<LocalWorkspace> load(String workspaceId);

  /// Adds [record] to its section.
  Future<LocalWorkspace> add(String workspaceId, WorkspaceRecord record);

  Future<LocalWorkspace> setStatus(
    String workspaceId,
    WorkspaceRecord record,
    WorkspaceStatus status,
  );

  /// Records a payment of [amount] kobo against a money record.
  Future<LocalWorkspace> pay(
    String workspaceId,
    WorkspaceRecord record,
    int amount,
  );

  Future<LocalWorkspace> remove(String workspaceId, WorkspaceRecord record);
}

/// Raised when a section isn't stored as a space module on the server.
class UnsupportedSpaceSection implements Exception {
  const UnsupportedSpaceSection(this.section);
  final WorkspaceSection section;
  @override
  String toString() => 'UnsupportedSpaceSection(${section.name})';
}
