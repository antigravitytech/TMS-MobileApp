import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/environment.dart';
import '../../workspace/domain/local_workspace.dart';
import '../../workspace/domain/workspace_kind.dart';
import '../domain/chores_board.dart';
import 'chores_board.dart';

export 'chores_board.dart' show ChoreDone, choresBoardProvider;

enum ChoreFilter {
  all(null),
  todo(WorkspaceStatus.todo),
  ip(WorkspaceStatus.inProgress),
  done(WorkspaceStatus.done);

  const ChoreFilter(this.status);
  final WorkspaceStatus? status;
  bool matches(WorkspaceRecord r) => status == null || r.status == status;
}

/// Due choices in the add sheet, kept as codes and translated in the UI.
const choreDues = ['today', 'tomorrow', 'week'];

class ChoreDraft {
  const ChoreDraft({this.who = 'Tobi', this.due = 'today', this.points = 10});
  final String who, due;
  final int points;
  ChoreDraft copyWith({String? who, String? due, int? points}) => ChoreDraft(
    who: who ?? this.who,
    due: due ?? this.due,
    points: points ?? this.points,
  );
}

class ChoresState {
  const ChoresState({
    this.filter = ChoreFilter.all,
    this.draft = const ChoreDraft(),
  });
  final ChoreFilter filter;
  final ChoreDraft draft;
  ChoresState copyWith({ChoreFilter? filter, ChoreDraft? draft}) =>
      ChoresState(filter: filter ?? this.filter, draft: draft ?? this.draft);
}

/// Chores for a workspace, newest additions first (empty while loading).
final choreItemsProvider = Provider.autoDispose
    .family<List<WorkspaceRecord>, String>(
      (ref, id) => ref.watch(choresBoardProvider(id)).value?.chores ?? const [],
    );

/// People a chore can go to (empty while loading).
final choreAssigneesProvider = Provider.autoDispose
    .family<List<ChorePerson>, String>(
      (ref, id) => ref.watch(choresBoardProvider(id)).value?.people ?? const [],
    );

/// Points a person can spend.
final familyPointsProvider = Provider.autoDispose.family<int, (String, String)>(
  (ref, args) =>
      ref.watch(choresBoardProvider(args.$1)).value?.points[args.$2] ?? 0,
);

/// What happened when a chore was added, with who it went to.
enum ChoreAdded { added, invalid, failed }

final choresControllerProvider = NotifierProvider.autoDispose
    .family<ChoresController, ChoresState, String>(ChoresController.new);

class ChoresController extends Notifier<ChoresState> {
  ChoresController(this.workspaceId);
  final String workspaceId;

  @override
  ChoresState build() => const ChoresState();

  ChoresBoardController get _board =>
      ref.read(choresBoardProvider(workspaceId).notifier);
  ChoresBoard? get _loaded => ref.read(choresBoardProvider(workspaceId)).value;

  void filter(ChoreFilter value) => state = state.copyWith(filter: value);

  /// Children who can earn get 10 points by default; others get none.
  void pickWho(String who) {
    final person = _loaded?.person(who);
    final earns = person != null && person.kid && person.earns;
    state = state.copyWith(
      draft: state.draft.copyWith(
        who: who,
        points: earns ? (state.draft.points == 0 ? 10 : state.draft.points) : 0,
      ),
    );
  }

  /// Picks the first person when the draft's isn't in this household.
  void ensureWho() {
    final people = _loaded?.people ?? const <ChorePerson>[];
    if (people.isEmpty || people.any((p) => p.name == state.draft.who)) return;
    pickWho(people.first.name);
  }

  void pickDue(String due) =>
      state = state.copyWith(draft: state.draft.copyWith(due: due));

  void stepPoints(int delta) => state = state.copyWith(
    draft: state.draft.copyWith(
      points: (state.draft.points + delta).clamp(0, 995),
    ),
  );

  /// Saves the draft. Live chores need a name; the preview uses its
  /// example chore for an empty name.
  Future<ChoreAdded> add(String name, String fallback) async {
    final d = state.draft;
    final live = ref.read(environmentProvider).isLive;
    final title = name.trim().isEmpty && !live ? fallback : name.trim();
    final who = _loaded?.person(d.who);
    if (title.isEmpty || who == null) return ChoreAdded.invalid;
    try {
      await _board.add((
        title: title,
        who: who,
        due: d.due,
        points: who.earns ? d.points : 0,
      ));
      if (ref.mounted) state = const ChoresState();
      return ChoreAdded.added;
    } catch (_) {
      return ChoreAdded.failed;
    }
  }

  Future<ChoreDone> toggle(WorkspaceRecord chore) => _board.toggleDone(chore);
  Future<bool> toggleStarted(WorkspaceRecord chore) =>
      _board.toggleStarted(chore);
  Future<ChoreDone> award(WorkspaceRecord chore) => _board.award(chore);
}
