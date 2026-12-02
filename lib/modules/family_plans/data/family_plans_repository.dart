import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/environment.dart';
import '../../../core/network/network_calls_repository.dart';
import '../../authentication/application/account_session.dart';
import '../../home/application/live_home.dart';
import '../../workspace/application/local_workspaces.dart';
import '../domain/family_plan.dart';
import 'live_family_plans_repository.dart';
import 'mock_family_plans_repository.dart';
import 'plan_recovery_store.dart';

final familyPlansRepositoryProvider = Provider<FamilyPlansRepository>((ref) {
  final env = ref.watch(environmentProvider);
  if (env.isLive) {
    final workspace = ref.watch(activeLiveWorkspaceProvider);
    final account = ref.watch(accountSessionProvider.select((a) => a?.id));
    return LiveFamilyPlansRepository(
      ref.watch(networkCallsRepositoryProvider),
      workspace: workspace,
      accountId: account,
      recovery: ref.watch(planRecoveryStoreProvider)(
        env.apiBaseUrl,
        account ?? '',
        workspace?.id ?? '',
      ),
      isCurrent: () => ref.mounted,
    );
  }
  return MockFamilyPlansRepository(
    ref.read(localWorkspacesProvider.notifier),
    () => ref.read(localWorkspacesProvider).requireValue.workspaces,
  );
});

abstract interface class FamilyPlansRepository {
  bool get isLive;
  String? get accountId;
  Future<FamilyPlans> load(String workspaceId);
  Future<void> create(String workspaceId, PlanDraft draft);
  Future<void> resume(String workspaceId, PendingPlan pending);
  Future<FamilyPlanStep> act(
    String workspaceId,
    FamilyPlan plan,
    FamilyPlanStep step,
  );
}
