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

abstract interface class EstateSpaceRepository {
  Future<EstateSnapshot> load(String workspaceId);
  Future<EstateSnapshot> addLevy(String workspaceId, String house, int kobo);
  Future<EstateSnapshot> payLevy(String workspaceId, String id, int kobo);
  Future<EstateSnapshot> addIssue(String workspaceId, String title);
  Future<EstateSnapshot> setIssueStage(
    String workspaceId,
    String id,
    int stage,
  );
  Future<EstateSnapshot> removeIssue(String workspaceId, String id);
  Future<EstateSnapshot> postNotice(String workspaceId, String text);
  Future<EstateSnapshot> createPoll(
    String workspaceId,
    String question,
    List<String> options,
  );
  Future<EstateSnapshot> vote(String workspaceId, int option);
}

/// The levy target from the `levies` module, in kobo (0 when absent).
int estateLevyTarget(LiveHomeData data) => dashboardKobo(
  data.modules
      .where((module) => module['key'] == 'levies')
      .firstOrNull?['target'],
);
