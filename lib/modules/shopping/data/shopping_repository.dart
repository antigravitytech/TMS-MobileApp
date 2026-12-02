import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/environment.dart';
import '../../../core/network/api_response.dart';
import '../../../core/network/network_calls_repository.dart';
import '../../authentication/domain/account.dart';
import '../../home/application/live_home.dart';
import '../../home/data/live_dashboard_data.dart';
import '../../home/data/live_space_projection.dart';
import '../../workspace/application/local_workspaces.dart';
import '../../workspace/domain/local_workspace.dart';
import '../../workspace/domain/workspace_kind.dart';
import '../domain/shopping_item_details.dart';

part 'live_shopping_repository.dart';
part 'mock_shopping_repository.dart';

final shoppingRepositoryProvider = Provider<ShoppingRepository>((ref) {
  if (ref.watch(environmentProvider).isLive) {
    return LiveShoppingRepository(
      ref.watch(networkCallsRepositoryProvider),
      workspace: ref.watch(activeLiveWorkspaceProvider),
    );
  }
  return MockShoppingRepository(
    ref.read(localWorkspacesProvider.notifier),
    () async =>
        ref.read(localWorkspacesProvider).value ??
        await ref.read(localWorkspacesProvider.future),
  );
});

abstract interface class ShoppingRepository {
  Future<List<WorkspaceRecord>> load(String workspaceId);
  Future<List<WorkspaceRecord>> add(
    String workspaceId,
    String title,
    String store,
    ShoppingItemDetails details,
  );
  Future<List<WorkspaceRecord>> incrementQuantity(
    String workspaceId,
    WorkspaceRecord item,
  );
  Future<List<WorkspaceRecord>> remove(
    String workspaceId,
    WorkspaceRecord item,
  );
  Future<List<WorkspaceRecord>> setStatus(
    String workspaceId,
    WorkspaceRecord item,
    WorkspaceStatus status,
  );
}
