import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../family/application/family_space.dart';
import '../../workspace/domain/local_workspace.dart';
import '../../workspace/domain/workspace_kind.dart';

enum RewardsTab { board, shop }

/// The child whose points the Rewards tab spends in the prototype.
const rewardsChild = 'Tobi';

class BoardPerson {
  const BoardPerson({
    required this.name,
    required this.role,
    required this.points,
    required this.choresDone,
    required this.choresTotal,
    required this.schoolDone,
    required this.schoolTotal,
    this.photo,
  });
  final String name, role;

  /// Their profile photo, when they have one.
  final String? photo;
  final int points, choresDone, choresTotal, schoolDone, schoolTotal;
}

class BoardStats {
  const BoardStats(this.chores, this.school, this.overdue, this.streak);
  final int chores, school, overdue, streak;
}

class RewardsView {
  const RewardsView(
    this.people,
    this.stats,
    this.rewards,
    this.childPoints, {
    this.child = rewardsChild,
    this.loading = false,
    this.error,
  });
  final List<BoardPerson> people;
  final BoardStats stats;
  final List<WorkspaceRecord> rewards;
  final int childPoints;

  /// The child spending points: the first child with an app account, or
  /// the prototype's.
  final String child;
  final bool loading;
  final Object? error;
}

final rewardsViewProvider = Provider.autoDispose.family<RewardsView, String>((
  ref,
  id,
) {
  final hub = ref.watch(familySpaceProvider(id));
  final space = hub.value?.space;
  if (space == null) {
    return RewardsView(
      const [],
      const BoardStats(0, 0, 0, 0),
      const [],
      0,
      loading: !hub.hasError,
      error: hub.error,
    );
  }
  final household = space.items(WorkspaceSection.household).toList();
  final child =
      household
          .where(
            (m) =>
                m.fields['householdRole'] == 'child' &&
                m.fields['userId'] != null,
          )
          .map(familyFirstName)
          .firstOrNull ??
      rewardsChild;
  final chores = space
      .items(WorkspaceSection.chores)
      .where((r) => r.fields['ledger'] != 'true')
      .toList();
  final school = space.items(WorkspaceSection.school).toList();
  bool done(WorkspaceRecord r) => r.status == WorkspaceStatus.done;
  final today = DateTime.now();
  final people = [
    for (final m in space.items(WorkspaceSection.household))
      () {
        final name = m.title.split(' ').first;
        final mine = chores.where((r) => r.person == name);
        final work = school.where((r) => r.person == name);
        return BoardPerson(
          name: name,
          role: m.fields['householdRole'] ?? 'child',
          points: space.availablePoints(name),
          choresDone: mine.where(done).length,
          choresTotal: mine.length,
          schoolDone: work.where(done).length,
          schoolTotal: work.length,
          photo: m.fields['photo'],
        );
      }(),
  ]..sort((a, b) => b.points.compareTo(a.points));
  final rewards = space.items(WorkspaceSection.rewards).toList()
    ..sort((a, b) => a.points.compareTo(b.points));
  return RewardsView(
    people,
    BoardStats(
      chores.where(done).length,
      school.where(done).length,
      space.records
          .where((r) => !done(r) && r.date != null && r.date!.isBefore(today))
          .length,
      people.where((p) => p.role == 'child' && p.points > 0).length,
    ),
    rewards,
    space.availablePoints(child),
    child: child,
  );
});

class RewardsState {
  const RewardsState({this.tab = RewardsTab.board, this.cheered = const {}});
  final RewardsTab tab;
  final Set<String> cheered;
}

final rewardsControllerProvider = NotifierProvider.autoDispose
    .family<RewardsController, RewardsState, String>(RewardsController.new);

class RewardsController extends Notifier<RewardsState> {
  RewardsController(this.workspaceId);
  final String workspaceId;

  @override
  RewardsState build() => const RewardsState();

  void tab(RewardsTab value) =>
      state = RewardsState(tab: value, cheered: state.cheered);

  /// Cheers someone once. Returns false when they were already cheered.
  bool cheer(String name) {
    if (state.cheered.contains(name)) return false;
    state = RewardsState(tab: state.tab, cheered: {...state.cheered, name});
    return true;
  }

  FamilySpace get _hub => ref.read(familySpaceProvider(workspaceId).notifier);

  /// Spends [child]'s points on [reward]. Returns false when it failed.
  Future<bool> give(WorkspaceRecord reward, String child) async {
    final person = _hub.person(child);
    if (person == null) return false;
    try {
      await _hub.redeem(reward, person);
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Adds a reward costing [cost] points. Returns false when it failed.
  Future<bool> addReward(String name, int cost) async {
    if (name.trim().isEmpty || cost <= 0) return false;
    try {
      await _hub.addReward(name.trim(), cost);
      return true;
    } catch (_) {
      return false;
    }
  }
}
