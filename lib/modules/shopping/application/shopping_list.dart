import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/environment.dart';
import '../../../core/network/api_response.dart';
import '../../authentication/application/account_session.dart';
import '../../authentication/domain/account.dart';
import '../../workspace/application/local_workspaces.dart';
import '../../workspace/domain/local_workspace.dart';
import '../../workspace/domain/workspace_kind.dart';
import '../data/shopping_repository.dart';
import '../domain/shopping_item_details.dart';

final shoppingListProvider = AsyncNotifierProvider.autoDispose
    .family<ShoppingList, List<WorkspaceRecord>, String>(
      ShoppingList.new,
      retry: (_, _) => null,
    );

class ShoppingList extends AsyncNotifier<List<WorkspaceRecord>> {
  ShoppingList(this.workspaceId);
  final String workspaceId;
  Future<void> _pending = Future.value();

  @override
  Future<List<WorkspaceRecord>> build() {
    if (!ref.watch(environmentProvider).isLive) {
      ref.watch(localWorkspacesProvider);
    }
    return guardSession(
      ref,
      () => ref.watch(shoppingRepositoryProvider).load(workspaceId),
    );
  }

  Future<void> add(String title, String store, ShoppingItemDetails details) =>
      _write(
        (repository) => repository.add(workspaceId, title, store, details),
      );

  Future<void> incrementQuantity(WorkspaceRecord item) =>
      _write((repository) => repository.incrementQuantity(workspaceId, item));

  Future<void> remove(WorkspaceRecord item) =>
      _write((repository) => repository.remove(workspaceId, item));

  Future<void> setStatus(WorkspaceRecord item, WorkspaceStatus status) =>
      _write((repository) => repository.setStatus(workspaceId, item, status));

  Future<void> _write(
    Future<List<WorkspaceRecord>> Function(ShoppingRepository) action,
  ) {
    final keepAlive = ref.keepAlive();
    final accountId = ref.read(accountSessionProvider)?.id;
    final result = _pending.then((_) async {
      await future;
      if (!ref.mounted || ref.read(accountSessionProvider)?.id != accountId) {
        throw const AccountFailure(NetworkFailureType.cancelled);
      }
      final updated = await guardSession(
        ref,
        () => action(ref.read(shoppingRepositoryProvider)),
      );
      if (ref.mounted && ref.read(accountSessionProvider)?.id == accountId) {
        state = AsyncData(updated);
      }
    });
    _pending = result.then<void>((_) {}, onError: (Object _, StackTrace _) {});
    return result.whenComplete(keepAlive.close);
  }
}
