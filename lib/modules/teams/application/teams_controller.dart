import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/environment.dart';
import '../../admin/application/admin_controller.dart'
    show canManageWorkspaceProvider;
import '../../authentication/application/account_session.dart';
import '../../tasks/domain/task.dart';
import '../data/teams_repository.dart';
import '../domain/team.dart';

final teamsProvider = FutureProvider.autoDispose<TeamDirectory>(
  (ref) => guardSession(ref, () => ref.watch(teamsRepositoryProvider).teams()),
  retry: (_, _) => null,
);

/// A team's members, loaded the first time its card is opened and kept
/// while the screen is open.
final teamMembersProvider = FutureProvider.autoDispose
    .family<List<TeamMember>, TeamItem>(
      (ref, team) => guardSession(
        ref,
        () => ref.read(teamsRepositoryProvider).members(team),
      ),
      retry: (_, _) => null,
    );

/// The team the team page shows.
final openedTeamProvider =
    NotifierProvider<OpenedTeam, ({String id, String name})?>(OpenedTeam.new);

class OpenedTeam extends Notifier<({String id, String name})?> {
  @override
  ({String id, String name})? build() => null;
  void open(TeamItem team) => state = (id: team.id, name: team.name);
}

/// One team for its page. Moving someone to a lane shows at once and goes
/// back if the save fails.
final teamDetailProvider = AsyncNotifierProvider.autoDispose
    .family<TeamDetailController, TeamDetail, String>(
      TeamDetailController.new,
      retry: (_, _) => null,
    );

class TeamDetailController extends AsyncNotifier<TeamDetail> {
  TeamDetailController(this.teamId);
  final String teamId;

  @override
  Future<TeamDetail> build() =>
      guardSession(ref, () => ref.watch(teamsRepositoryProvider).team(teamId));

  Future<void> setLane(TeamMember member, String? laneId) async {
    final before = state.value;
    if (before == null || member.laneId == laneId) return;
    state = AsyncData(
      before.withMembers([
        for (final m in before.members)
          m.membershipId == member.membershipId ? m.withLane(laneId) : m,
      ]),
    );
    try {
      await guardSession(
        ref,
        () => ref
            .read(teamsRepositoryProvider)
            .setLane(teamId, member.membershipId, laneId),
      );
    } catch (_) {
      if (ref.mounted) state = AsyncData(before);
      rethrow;
    }
  }

  TeamAdminRepository get _admin => ref.read(teamAdminRepositoryProvider);

  /// Runs a team change, then reloads the team and the teams list.
  Future<void> _change(Future<void> Function() write) async {
    await guardSession(ref, write);
    if (!ref.mounted) return;
    ref
      ..invalidate(teamsProvider)
      ..invalidateSelf();
  }

  Future<void> edit({required String name, required String description}) {
    if (name.trim().isEmpty) throw TeamInputError.name;
    return _change(
      () => _admin.update(teamId, name: name, description: description),
    );
  }

  Future<void> setLead(String userId) =>
      _change(() => _admin.setLead(teamId, userId));

  /// Adds people one by one, as the API takes one person a request.
  Future<void> addMembers(Iterable<String> userIds) => _change(() async {
    for (final id in userIds) {
      await _admin.addMember(teamId, id);
    }
  });

  Future<void> removeMember(TeamMember member) =>
      _change(() => _admin.removeMember(teamId, member.membershipId));

  Future<void> createLane(String name) {
    if (name.trim().isEmpty) throw TeamInputError.name;
    return _change(() => _admin.createLane(teamId, name));
  }

  /// Deletes the team. Its page has nothing left to show.
  Future<void> delete() async {
    await guardSession(ref, () => _admin.delete(teamId));
    ref.invalidate(teamsProvider);
  }
}

/// Whether I can change the team: workspace owners and admins, and the lead.
final teamCanManageProvider = Provider.autoDispose.family<bool, String>((
  ref,
  teamId,
) {
  final team = ref.watch(teamDetailProvider(teamId)).value;
  if (team == null) return false;
  if (ref.watch(canManageWorkspaceProvider)) return true;
  final me = ref.watch(environmentProvider).isLive
      ? ref.watch(accountSessionProvider)?.id
      : 'mock-me';
  return team.leadId == me;
});

final teamTasksProvider = FutureProvider.autoDispose
    .family<List<TaskItem>, String>(
      (ref, id) =>
          guardSession(ref, () => ref.watch(teamsRepositoryProvider).tasks(id)),
      retry: (_, _) => null,
    );

final teamRoutinesProvider = FutureProvider.autoDispose
    .family<List<TeamRoutine>, String>(
      (ref, id) => guardSession(
        ref,
        () => ref.watch(teamsRepositoryProvider).routines(id),
      ),
      retry: (_, _) => null,
    );

final teamFilesProvider = FutureProvider.autoDispose
    .family<List<TeamFile>, String>(
      (ref, id) =>
          guardSession(ref, () => ref.watch(teamsRepositoryProvider).files(id)),
      retry: (_, _) => null,
    );

/// "New team": checks the draft, creates the team and refreshes the list.
/// The state is whether a save is running.
final newTeamProvider = NotifierProvider.autoDispose<NewTeamController, bool>(
  NewTeamController.new,
);

class NewTeamController extends Notifier<bool> {
  @override
  bool build() => false;

  Future<({String id, String name})> create(TeamDraft input) async {
    final draft = validTeamDraft(input);
    if (state) throw StateError('A team is already being created.');
    state = true;
    try {
      final made = await guardSession(
        ref,
        () => ref.read(teamsRepositoryProvider).create(draft),
      );
      ref.invalidate(teamsProvider);
      return made;
    } finally {
      if (ref.mounted) state = false;
    }
  }
}
