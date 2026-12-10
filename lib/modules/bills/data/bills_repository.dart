import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/environment.dart';
import '../../../core/network/api_response.dart';
import '../../../core/network/network_calls_repository.dart';
import '../../authentication/domain/account.dart';
import '../../home/application/live_home.dart';
import '../../home/data/live_dashboard_data.dart';
import '../../home/data/live_space_projection.dart';
import '../../individual/data/individual_space_repository.dart'
    show spaceAmount;
import '../../workspace/application/local_workspaces.dart';
import '../../workspace/domain/local_workspace.dart';
import '../../workspace/domain/workspace_kind.dart';

part 'live_bills_repository.dart';
part 'mock_bills_repository.dart';

final billsRepositoryProvider = Provider<BillsRepository>((ref) {
  if (ref.watch(environmentProvider).isLive) {
    return LiveBillsRepository(
      ref.watch(networkCallsRepositoryProvider),
      workspace: ref.watch(activeLiveWorkspaceProvider),
    );
  }
  return MockBillsRepository(
    ref.read(localWorkspacesProvider.notifier),
    () async =>
        ref.read(localWorkspacesProvider).value ??
        await ref.read(localWorkspacesProvider.future),
  );
});

/// A new bill, matching the web Add bill form. [amount] and [paid] are in
/// kobo; [paid] is what has already been paid towards it.
typedef BillDraft = ({
  String name,
  int amount,
  int paid,
  DateTime? due,
  String note,
});

/// The family's bills. Each change returns the whole updated list.
abstract interface class BillsRepository {
  Future<List<WorkspaceRecord>> load(String workspaceId);
  Future<List<WorkspaceRecord>> add(String workspaceId, BillDraft draft);

  /// Records a payment of [amount] kobo against [bill].
  Future<List<WorkspaceRecord>> pay(
    String workspaceId,
    WorkspaceRecord bill,
    int amount,
  );
}
