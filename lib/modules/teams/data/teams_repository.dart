import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/environment.dart';
import '../../../core/network/api_response.dart';
import '../../../core/network/network_calls_repository.dart';
import '../../authentication/domain/account.dart';
import '../../home/application/live_home.dart';
import '../../workspace/application/local_workspaces.dart';
import '../../workspace/application/workspace_preview.dart';
import '../../tasks/data/tasks_repository.dart';
import '../../tasks/domain/task.dart';
import '../domain/team.dart';

part 'live_teams_repository.dart';
part 'mock_teams_repository.dart';
part 'team_admin_repository.dart';
part 'live_team_admin.dart';
part 'mock_team_admin.dart';

final teamsRepositoryProvider = Provider<TeamsRepository>((ref) {
  if (!ref.watch(environmentProvider).isLive) {
    return MockTeamsRepository(
      ref.read(workspacePreviewProvider),
      ref.read(tasksRepositoryProvider),
      // The open preview workspace's own name, such as an alumni group.
      workspace: ref.watch(
        localWorkspacesProvider.select((w) => w.value?.active?.name),
      ),
    );
  }
  return LiveTeamsRepository(
    ref.watch(networkCallsRepositoryProvider),
    workspace: ref.watch(activeLiveWorkspaceProvider),
  );
});

abstract class TeamsRepository {
  Future<TeamDirectory> teams();

  /// A team's members, loaded when its card is opened.
  Future<List<TeamMember>> members(TeamItem team);

  /// One team with its members, lanes and figures.
  Future<TeamDetail> team(String id);

  /// Puts a member in a lane, or in none when [laneId] is null.
  Future<void> setLane(String teamId, String membershipId, String? laneId);

  /// The team's open tasks, soonest due first.
  Future<List<TaskItem>> tasks(String teamId);
  Future<List<TeamRoutine>> routines(String teamId);
  Future<List<TeamFile>> files(String teamId);

  /// Creates a team; owners and admins only. Answers with its id and name.
  Future<({String id, String name})> create(TeamDraft draft);
}
