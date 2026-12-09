import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_response.dart';
import '../../authentication/application/account_session.dart';
import '../../authentication/domain/account.dart';
import '../../home/application/live_home.dart';
import '../../workspace/domain/local_workspace.dart';
import '../../workspace/domain/workspace_kind.dart';
import '../data/alumni_dues_repository.dart';
import '../domain/alumni_board.dart';

typedef AlumniDuesState = ({AlumniDuesSnapshot snapshot, bool saving});

/// Active workspace members for committee leads and members.
final alumniMembersProvider = FutureProvider.autoDispose
    .family<List<AlumniMember>, String>(
      (ref, workspaceId) => guardSession(
        ref,
        () => ref.read(alumniDuesRepositoryProvider).members(workspaceId),
      ),
      retry: (_, _) => null,
    );

final alumniDuesProvider = AsyncNotifierProvider.autoDispose
    .family<AlumniDuesController, AlumniDuesState, String>(
      AlumniDuesController.new,
      retry: (_, _) => null,
    );

class AlumniDuesController extends AsyncNotifier<AlumniDuesState> {
  AlumniDuesController(this.workspaceId);

  final String workspaceId;

  @override
  Future<AlumniDuesState> build() async {
    ref.watch(accountSessionProvider.select((account) => account?.id));
    final repo = ref.watch(alumniDuesRepositoryProvider);
    final snapshot = await guardSession(ref, () => repo.load(workspaceId));
    return (snapshot: snapshot, saving: false);
  }

  /// Adds [pledge] for each of [members], one row each, as the web does.
  Future<void> add(List<AlumniMember> members, AlumniPledge pledge) async {
    if (members.isEmpty) throw AlumniDuesInputError.members;
    await _write((repo) async {
      AlumniDuesSnapshot? last;
      for (final member in {for (final m in members) m.id: m}.values) {
        last = await repo.add(workspaceId, member, pledge);
      }
      return last!;
    }, reconcileOnFailure: members.length > 1);
  }

  /// Reads the "Add pledge" form, members first as they come first on it.
  Future<void> addPledge(
    List<AlumniMember> members, {
    required String amount,
    required String paid,
    DateTime? due,
    String note = '',
  }) async {
    if (members.isEmpty) throw AlumniDuesInputError.members;
    await add(
      members,
      parseAlumniPledge(amount: amount, paid: paid, due: due, note: note),
    );
  }

  Future<void> pay(WorkspaceRecord quote, int kobo) =>
      _withCurrentDue(quote, (repo, due) {
        if (kobo <= 0 || kobo > due.outstanding) {
          throw AlumniDuesInputError.changed;
        }
        return repo.pay(workspaceId, due.id, kobo);
      });

  Future<void> remove(WorkspaceRecord quote) =>
      _withCurrentDue(quote, (repo, due) => repo.remove(workspaceId, due.id));

  Future<void> postNotice(String input) async {
    final text = input.trim();
    if (text.isEmpty) throw AlumniDuesInputError.notice;
    await _write((repo) => repo.postNotice(workspaceId, text));
  }

  Future<void> removeNotice(WorkspaceRecord notice) =>
      _withLatest((repo, latest) {
        final row = latest.workspace
            .items(WorkspaceSection.notices)
            .where((r) => r.id == notice.id)
            .firstOrNull;
        if (row == null) throw AlumniDuesInputError.changed;
        return repo.removeNotice(workspaceId, notice.id);
      });

  /// Adds a committee with its [lead] and [members]. If the server keeps
  /// only the name, the lead and members are set on the new column.
  Future<void> addCommittee(
    String input, {
    String? lead,
    List<String> members = const [],
  }) async {
    final name = input.trim();
    if (name.isEmpty) throw AlumniDuesInputError.committee;
    final ids = {?lead, ...members}.toList();
    await _write((repo) async {
      final added = await repo.addCommittee(
        workspaceId,
        name,
        lead: lead,
        members: ids,
      );
      final column = added.committees.where((c) => c.name == name).lastOrNull;
      if (column == null || ids.isEmpty) return added;
      final kept =
          (lead == null || column.lead == lead) &&
          ids.every(column.memberIds.contains);
      return kept
          ? added
          : repo.setCommitteeMembers(workspaceId, column.id, lead, ids);
    }, reconcileOnFailure: true);
  }

  /// Adds a to-do card to [committee].
  Future<void> addTodo(AlumniCommittee committee, String input) async {
    final title = input.trim();
    if (title.isEmpty) throw AlumniDuesInputError.todo;
    await _withLatest((repo, latest) {
      final column = _column(latest, committee);
      return repo.addTodo(workspaceId, column.name, title);
    });
  }

  /// Replaces [committee]'s lead and members; [lead] must be a member.
  Future<void> setCommitteeMembers(
    AlumniCommittee committee,
    String? lead,
    List<String> userIds,
  ) {
    final ids = {...userIds}.toList();
    if (lead != null && !ids.contains(lead)) ids.insert(0, lead);
    return _withLatest((repo, latest) {
      _column(latest, committee);
      return repo.setCommitteeMembers(workspaceId, committee.id, lead, ids);
    });
  }

  Future<void> removeCard(AlumniCommittee committee, AlumniCard card) =>
      _withLatest((repo, latest) {
        final column = _column(latest, committee);
        final current = column.cards
            .where((c) => c.index == card.index)
            .firstOrNull;
        if (current == null || current.title != card.title) {
          throw AlumniDuesInputError.changed;
        }
        return repo.removeCard(workspaceId, committee.id, card.index);
      });

  Future<void> removeCommittee(AlumniCommittee committee) =>
      _withLatest((repo, latest) {
        _column(latest, committee);
        return repo.removeCommittee(workspaceId, committee.id);
      });

  Future<void> setActivity(
    WorkspaceRecord classmate,
    AlumniActivity activity,
  ) => _withLatest((repo, latest) {
    _classmate(latest, classmate);
    return repo.setActivity(workspaceId, classmate.id, activity);
  });

  Future<void> removeClassmate(WorkspaceRecord classmate) =>
      _withLatest((repo, latest) {
        _classmate(latest, classmate);
        return repo.removeClassmate(workspaceId, classmate.id);
      });

  AlumniCommittee _column(AlumniDuesSnapshot latest, AlumniCommittee quote) {
    final column = latest.committees.where((c) => c.id == quote.id).firstOrNull;
    if (column == null || column.name != quote.name) {
      throw AlumniDuesInputError.changed;
    }
    return column;
  }

  void _classmate(AlumniDuesSnapshot latest, WorkspaceRecord quote) {
    final row = latest.workspace
        .items(WorkspaceSection.directory)
        .where((r) => r.id == quote.id)
        .firstOrNull;
    if (row == null || row.title != quote.title) {
      throw AlumniDuesInputError.changed;
    }
  }

  /// Reloads, then runs [action] against the latest snapshot; a failure
  /// refreshes the screen so the user sees what changed.
  Future<void> _withLatest(
    Future<AlumniDuesSnapshot> Function(
      AlumniDuesRepository,
      AlumniDuesSnapshot,
    )
    action,
  ) => _write((repo) async {
    final latest = await guardSession(ref, () => repo.load(workspaceId));
    if (!ref.mounted ||
        ref.read(activeLiveWorkspaceProvider)?.id != workspaceId) {
      throw const AccountFailure(NetworkFailureType.forbidden);
    }
    return action(repo, latest);
  }, reconcileOnFailure: true);

  Future<void> _withCurrentDue(
    WorkspaceRecord quote,
    Future<AlumniDuesSnapshot> Function(AlumniDuesRepository, WorkspaceRecord)
    action,
  ) => _write((repo) async {
    final latest = await guardSession(ref, () => repo.load(workspaceId));
    if (!ref.mounted ||
        ref.read(activeLiveWorkspaceProvider)?.id != workspaceId) {
      throw const AccountFailure(NetworkFailureType.forbidden);
    }
    final due = latest.workspace
        .items(WorkspaceSection.dues)
        .where((row) => row.id == quote.id)
        .firstOrNull;
    if (due == null ||
        due.paid != quote.paid ||
        due.amount != quote.amount ||
        due.title != quote.title) {
      throw AlumniDuesInputError.changed;
    }
    return action(repo, due);
  }, reconcileOnFailure: true);

  Future<void> _write(
    Future<AlumniDuesSnapshot> Function(AlumniDuesRepository) action, {
    bool reconcileOnFailure = false,
  }) async {
    final current = state.asData?.value;
    if (current == null || state.isLoading || current.saving) {
      throw const AccountFailure(NetworkFailureType.conflict);
    }
    final active = ref.read(activeLiveWorkspaceProvider);
    if (active == null ||
        active.id != workspaceId ||
        active.subtype != 'alumni') {
      throw const AccountFailure(NetworkFailureType.forbidden);
    }

    final repo = ref.read(alumniDuesRepositoryProvider);
    final keepAlive = ref.keepAlive();
    state = AsyncData((snapshot: current.snapshot, saving: true));
    bool stillActive() =>
        ref.mounted && ref.read(activeLiveWorkspaceProvider) == active;
    try {
      final result = await guardSession(ref, () => action(repo));
      if (stillActive()) {
        state = AsyncData((snapshot: result, saving: false));
        ref.invalidate(liveHomeProvider(active));
      }
    } on Exception {
      if (reconcileOnFailure && stillActive()) {
        ref.invalidate(liveHomeProvider(active));
        final refreshed = await AsyncValue.guard(
          () => guardSession(ref, () => repo.load(workspaceId)),
        );
        if (stillActive()) {
          state = refreshed.whenData(
            (snapshot) => (snapshot: snapshot, saving: false),
          );
        }
      }
      rethrow;
    } finally {
      if (ref.mounted &&
          state.value?.saving == true &&
          identical(
            state.value?.snapshot.workspace,
            current.snapshot.workspace,
          )) {
        state = AsyncData(current);
      }
      keepAlive.close();
    }
  }
}
