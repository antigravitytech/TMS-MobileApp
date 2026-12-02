import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/environment.dart';
import '../../authentication/application/account_session.dart';
import '../../workspace/application/local_workspaces.dart';
import '../../workspace/domain/local_workspace.dart';
import '../data/bills_repository.dart';

/// A family's bills. Loads once; adding or paying replaces the list with
/// the server's copy. Writes run one after another.
final billsListProvider = AsyncNotifierProvider.autoDispose
    .family<BillsList, List<WorkspaceRecord>, String>(
      BillsList.new,
      retry: (_, _) => null,
    );

class BillsList extends AsyncNotifier<List<WorkspaceRecord>> {
  BillsList(this.workspaceId);
  final String workspaceId;
  Future<void> _pending = Future.value();

  @override
  Future<List<WorkspaceRecord>> build() {
    if (!ref.watch(environmentProvider).isLive) {
      ref.watch(localWorkspacesProvider);
    }
    return guardSession(
      ref,
      () => ref.watch(billsRepositoryProvider).load(workspaceId),
    );
  }

  Future<void> add(BillDraft draft) =>
      _write((repository) => repository.add(workspaceId, draft));

  Future<void> pay(WorkspaceRecord bill, int amount) =>
      _write((repository) => repository.pay(workspaceId, bill, amount));

  Future<void> _write(
    Future<List<WorkspaceRecord>> Function(BillsRepository) action,
  ) {
    final result = _pending.then((_) async {
      await future;
      if (!ref.mounted) return;
      final updated = await guardSession(
        ref,
        () => action(ref.read(billsRepositoryProvider)),
      );
      if (ref.mounted) state = AsyncData(updated);
    });
    _pending = result.then<void>((_) {}, onError: (Object _, StackTrace _) {});
    return result;
  }
}
