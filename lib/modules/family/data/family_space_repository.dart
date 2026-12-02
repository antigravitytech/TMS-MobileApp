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

import 'family_home_api.dart';
import 'family_home_records.dart';

part 'live_family_space_repository.dart';
part 'mock_family_space_repository.dart';

final familySpaceRepositoryProvider = Provider<FamilySpaceRepository>((ref) {
  if (ref.watch(environmentProvider).isLive) {
    return LiveFamilySpaceRepository(
      ref.watch(networkCallsRepositoryProvider),
      workspace: ref.watch(activeLiveWorkspaceProvider),
    );
  }
  return MockFamilySpaceRepository(
    ref.read(localWorkspacesProvider.notifier),
    () async =>
        ref.read(localWorkspacesProvider).value ??
        await ref.read(localWorkspacesProvider.future),
  );
});

/// The family hub: the household, errands, the gate visitor, rewards and
/// points, as one workspace the Family screens already render.
class FamilyHub {
  const FamilyHub(this.space, {this.canManage = true});
  final LocalWorkspace space;

  /// Owners and admins (the parents) give and spend points.
  final bool canManage;
}

/// The family's errands, gate visitors, rewards and points. Each change
/// returns the whole updated hub.
abstract interface class FamilySpaceRepository {
  Future<FamilyHub> load(String workspaceId);

  /// "Say an errand": who runs it, what for, and cash given in kobo.
  Future<FamilyHub> addErrand(
    String workspaceId, {
    required String who,
    required String title,
    int issued = 0,
  });
  Future<FamilyHub> changeReceived(String workspaceId, WorkspaceRecord errand);

  Future<FamilyHub> addReward(String workspaceId, String name, int cost);
  Future<FamilyHub> redeem(
    String workspaceId,
    WorkspaceRecord reward,
    WorkspaceRecord person,
  );
  Future<FamilyHub> award(
    String workspaceId,
    WorkspaceRecord person,
    int points,
  );

  /// A visitor waiting at the gate.
  Future<FamilyHub> logVisitor(String workspaceId, String name);

  /// Let in ([allow]) or ask to wait.
  Future<FamilyHub> decideVisitor(
    String workspaceId,
    WorkspaceRecord visitor, {
    required bool allow,
  });
}

/// A household record's first name, which keys points.
String familyFirstName(WorkspaceRecord person) => person.title.split(' ').first;
