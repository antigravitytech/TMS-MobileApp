import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/network_calls_repository.dart';
import '../../home/application/live_home.dart';
import '../../workspace/domain/local_workspace.dart';
import 'live_church_notices_repository.dart';

final churchNoticesRepositoryProvider = Provider<ChurchNoticesRepository>(
  (ref) => LiveChurchNoticesRepository(
    ref.watch(networkCallsRepositoryProvider),
    ref.watch(activeLiveWorkspaceProvider),
  ),
);

/// Church notices: the `notices` module of the workspace's space, over
/// `/home/get-space/` and `/home/space-action/`. Each call returns the
/// notices newest first.
abstract interface class ChurchNoticesRepository {
  Future<List<WorkspaceRecord>> load(String workspaceId);
  Future<List<WorkspaceRecord>> post(String workspaceId, String text);
  Future<List<WorkspaceRecord>> remove(String workspaceId, String id);
}
