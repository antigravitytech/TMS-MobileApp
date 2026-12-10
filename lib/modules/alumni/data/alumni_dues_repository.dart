import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/network_calls_repository.dart';
import '../../home/application/live_home.dart';
import '../../home/data/live_dashboard_data.dart';
import '../../home/data/live_space_projection.dart';
import '../../workspace/domain/local_workspace.dart';
import '../domain/alumni_board.dart';
import '../domain/alumni_drafts.dart';

export '../domain/alumni_drafts.dart';
import 'live_alumni_dues_repository.dart';

/// The Alumni space: projected records, the dues target and the committee
/// board, which keeps its column grouping.
typedef AlumniDuesSnapshot = ({
  LocalWorkspace workspace,
  int target,
  List<AlumniCommittee> committees,
});

/// People statuses the directory uses for classmate activity.
enum AlumniActivity {
  active('yes'),
  occasional('maybe'),
  inactive('no'),
  invited('invited');

  const AlumniActivity(this.apiValue);
  final String apiValue;
}

final alumniDuesRepositoryProvider = Provider<AlumniDuesRepository>(
  (ref) => LiveAlumniDuesRepository(
    ref.watch(networkCallsRepositoryProvider),
    ref.watch(activeLiveWorkspaceProvider),
  ),
);

abstract interface class AlumniDuesRepository {
  Future<AlumniDuesSnapshot> load(String workspaceId);

  /// Adds one pledge row for [member], linked to their account.
  Future<AlumniDuesSnapshot> add(
    String workspaceId,
    AlumniMember member,
    AlumniPledge pledge,
  );
  Future<AlumniDuesSnapshot> pay(String workspaceId, String id, int kobo);
  Future<AlumniDuesSnapshot> remove(String workspaceId, String id);
  Future<AlumniDuesSnapshot> postNotice(String workspaceId, String text);
  Future<AlumniDuesSnapshot> removeNotice(String workspaceId, String id);

  /// Adds a committee column with its lead and members.
  Future<AlumniDuesSnapshot> addCommittee(
    String workspaceId,
    String name, {
    String? lead,
    List<String> members,
  });

  /// Adds a to-do card to the committee named [column].
  Future<AlumniDuesSnapshot> addTodo(
    String workspaceId,
    String column,
    String title,
  );
  Future<AlumniDuesSnapshot> setCommitteeMembers(
    String workspaceId,
    String column,
    String? lead,
    List<String> userIds,
  );
  Future<AlumniDuesSnapshot> removeCard(
    String workspaceId,
    String column,
    int index,
  );
  Future<AlumniDuesSnapshot> removeCommittee(String workspaceId, String column);
  Future<AlumniDuesSnapshot> setActivity(
    String workspaceId,
    String id,
    AlumniActivity activity,
  );
  Future<AlumniDuesSnapshot> removeClassmate(String workspaceId, String id);

  /// Active workspace members, for committee leads and members.
  Future<List<AlumniMember>> members(String workspaceId);
}

DashboardJson? alumniBoardModule(LiveHomeData data) =>
    data.modules.where((module) => module['key'] == 'committees').firstOrNull;

DashboardJson? alumniDuesModule(LiveHomeData data) => data.modules
    .where((module) => module['key'] == 'dues' && module['items'] is List)
    .firstOrNull;

int alumniDuesTarget(LiveHomeData data) =>
    dashboardKobo(alumniDuesModule(data)?['target']);
