import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/network_calls_repository.dart';
import '../../home/application/live_home.dart';
import '../../home/data/live_dashboard_data.dart';
import '../../home/data/live_space_projection.dart';
import '../../workspace/domain/local_workspace.dart';
import 'live_estate_space_repository.dart';

/// The Estate space: projected records and the levy target.
typedef EstateSnapshot = ({LocalWorkspace workspace, int target});

/// Facility issue stages as checklist statuses: reported, being fixed, fixed.
const estateIssueStatuses = ['open', 'doing', 'done'];

final estateSpaceRepositoryProvider = Provider<EstateSpaceRepository>(
  (ref) => LiveEstateSpaceRepository(
    ref.watch(networkCallsRepositoryProvider),
    ref.watch(activeLiveWorkspaceProvider),
  ),
);

/// A workspace member a levy can be for, or an issue assigned to.
typedef EstateResident = ({
  String id,
  String name,
  String detail,
  String? photo,
});

/// A levy's amounts in kobo, its due date and note.
typedef EstateLevy = ({int amount, int paid, DateTime? due, String note});

/// A facility issue: what's wrong, who fixes it (a user id), when by.
typedef EstateIssue = ({
  String title,
  String? owner,
  DateTime? due,
  String note,
});

abstract interface class EstateSpaceRepository {
  Future<EstateSnapshot> load(String workspaceId);

  /// Active workspace members, for the levy and issue pickers.
  Future<List<EstateResident>> members(String workspaceId);
  Future<EstateSnapshot> addLevy(
    String workspaceId,
    EstateResident resident,
    EstateLevy levy,
  );
  Future<EstateSnapshot> payLevy(String workspaceId, String id, int kobo);
  Future<EstateSnapshot> removeLevy(String workspaceId, String id);
  Future<EstateSnapshot> addIssue(String workspaceId, EstateIssue issue);
  Future<EstateSnapshot> setIssueStage(
    String workspaceId,
    String id,
    int stage,
  );
  Future<EstateSnapshot> removeIssue(String workspaceId, String id);
  Future<EstateSnapshot> postNotice(String workspaceId, String text);
  Future<EstateSnapshot> removeNotice(String workspaceId, String id);
}

/// The levy target from the `levies` module, in kobo (0 when absent).
int estateLevyTarget(LiveHomeData data) => dashboardKobo(
  data.modules
      .where((module) => module['key'] == 'levies')
      .firstOrNull?['target'],
);
