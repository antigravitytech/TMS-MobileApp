import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_response.dart';
import '../../authentication/application/account_session.dart';
import '../../authentication/domain/account.dart';
import '../../home/application/live_home.dart';
import '../../workspace/domain/local_workspace.dart';
import '../../workspace/domain/workspace_amount.dart';
import '../../workspace/domain/workspace_kind.dart';
import '../data/alumni_dues_repository.dart';
import '../domain/alumni_board.dart';

enum AlumniDuesInputError implements Exception {
  name,
  amount,
  changed,
  notice,
  question,
  options,
  existingPoll,
  committee,
  classmate,
}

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

  Future<void> add(String name, String amount) async {
    final member = name.trim();
    if (member.isEmpty) throw AlumniDuesInputError.name;
    final kobo = parseWorkspaceAmount(amount);
    if (kobo == null || kobo <= 0) throw AlumniDuesInputError.amount;
    await _write((repo) => repo.add(workspaceId, member, kobo));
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

  /// Starts the class poll. [optionLines] holds one option per line; the
  /// API takes them comma-separated, so options may not contain commas.
  Future<void> createPoll(String input, String optionLines) async {
    final question = input.trim();
    if (question.isEmpty) throw AlumniDuesInputError.question;
    final options = [
      for (final line in optionLines.split('\n'))
        if (line.trim().isNotEmpty) line.trim(),
    ];
    final distinct = {for (final option in options) option.toLowerCase()};
    if (options.length < 2 ||
        options.length > 8 ||
        distinct.length != options.length ||
        options.any((option) => option.contains(','))) {
      throw AlumniDuesInputError.options;
    }
    await _write((repo) async {
      final latest = await guardSession(ref, () => repo.load(workspaceId));
      if (!ref.mounted ||
          ref.read(activeLiveWorkspaceProvider)?.id != workspaceId) {
        throw const AccountFailure(NetworkFailureType.cancelled);
      }
      // The failure reload then shows the poll someone else started.
      if (latest.workspace.items(WorkspaceSection.poll).isNotEmpty) {
        throw AlumniDuesInputError.existingPoll;
      }
      return repo.createPoll(workspaceId, question, options);
    }, reconcileOnFailure: true);
  }

  /// Casts or changes the caller's vote on [poll], if it is still current.
  Future<void> vote(WorkspaceRecord poll, int option) => _write((repo) async {
    final current = state.requireValue.snapshot;
    final live = current.workspace
        .items(WorkspaceSection.poll)
        .where((row) => row.id == poll.id)
        .firstOrNull;
    if (live == null ||
        live.title != poll.title ||
        option < 0 ||
        option >= live.options.length ||
        option >= poll.options.length ||
        live.options[option] != poll.options[option]) {
      throw const AccountFailure(NetworkFailureType.conflict);
    }
    if (live.vote == option) return current;
    return repo.vote(workspaceId, option);
  });

  Future<void> addCommittee(String input) async {
    final name = input.trim();
    if (name.isEmpty) throw AlumniDuesInputError.committee;
    await _write((repo) => repo.addCommittee(workspaceId, name));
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

  Future<void> addClassmate(String input) async {
    final name = input.trim();
    if (name.isEmpty) throw AlumniDuesInputError.classmate;
    await _write((repo) => repo.addClassmate(workspaceId, name));
  }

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
