import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_response.dart';
import '../../authentication/application/account_session.dart';
import '../../authentication/domain/account.dart';
import '../../home/application/live_home.dart';
import '../../workspace/domain/local_workspace.dart';
import '../../workspace/domain/workspace_amount.dart';
import '../data/estate_space_repository.dart';

enum EstateInputError implements Exception {
  /// No house or resident picked for a levy.
  house,
  amount,
  paid,
  changed,
  issue,
  notice,
}

typedef EstateSpaceState = ({EstateSnapshot snapshot, bool saving});

/// Active workspace members, for picking who a levy is for and who fixes
/// an issue.
final estateMembersProvider = FutureProvider.autoDispose
    .family<List<EstateResident>, String>(
      (ref, workspaceId) => guardSession(
        ref,
        () => ref.read(estateSpaceRepositoryProvider).members(workspaceId),
      ),
      retry: (_, _) => null,
    );

final estateSpaceProvider = AsyncNotifierProvider.autoDispose
    .family<EstateSpace, EstateSpaceState, String>(
      EstateSpace.new,
      retry: (_, _) => null,
    );

/// Live Estate levies, facility issues and notices.
class EstateSpace extends AsyncNotifier<EstateSpaceState> {
  EstateSpace(this.workspaceId);

  final String workspaceId;

  @override
  Future<EstateSpaceState> build() async {
    ref.watch(accountSessionProvider.select((account) => account?.id));
    final repo = ref.watch(estateSpaceRepositoryProvider);
    final snapshot = await guardSession(ref, () => repo.load(workspaceId));
    return (snapshot: snapshot, saving: false);
  }

  /// Adds a levy for each of [residents], one row each, as the web does.
  /// [paid] may be blank for nothing paid yet.
  Future<void> addLevy(
    List<EstateResident> residents, {
    required String amount,
    String paid = '',
    DateTime? due,
    String note = '',
  }) async {
    if (residents.isEmpty) throw EstateInputError.house;
    final kobo = parseWorkspaceAmount(amount);
    if (kobo == null || kobo <= 0) throw EstateInputError.amount;
    final already = paid.trim().isEmpty ? 0 : parseWorkspaceAmount(paid);
    if (already == null || already < 0 || already > kobo) {
      throw EstateInputError.paid;
    }
    final levy = (amount: kobo, paid: already, due: due, note: note.trim());
    await _write((repo) async {
      EstateSnapshot? last;
      for (final resident in {for (final r in residents) r.id: r}.values) {
        last = await repo.addLevy(workspaceId, resident, levy);
      }
      return last!;
    });
  }

  /// Records [kobo] against [quote] if its balance is unchanged on the server.
  Future<void> payLevy(WorkspaceRecord quote, int kobo) =>
      _withLatest((repo, latest) {
        final levy = _row(latest, quote);
        if (levy.paid != quote.paid ||
            levy.amount != quote.amount ||
            kobo <= 0 ||
            kobo > levy.outstanding) {
          throw EstateInputError.changed;
        }
        return repo.payLevy(workspaceId, levy.id, kobo);
      });

  Future<void> removeLevy(WorkspaceRecord levy) => _withLatest((repo, latest) {
    _row(latest, levy);
    return repo.removeLevy(workspaceId, levy.id);
  });

  /// Reports an issue, optionally assigned to [owner] (a user id).
  Future<void> addIssue(
    String input, {
    String? owner,
    DateTime? due,
    String note = '',
  }) async {
    final title = input.trim();
    if (title.isEmpty) throw EstateInputError.issue;
    final issue = (title: title, owner: owner, due: due, note: note.trim());
    await _write((repo) => repo.addIssue(workspaceId, issue));
  }

  Future<void> setIssueStage(WorkspaceRecord issue, int stage) =>
      _withLatest((repo, latest) {
        if (stage < 0 || stage >= estateIssueStatuses.length) {
          throw EstateInputError.changed;
        }
        _row(latest, issue);
        return repo.setIssueStage(workspaceId, issue.id, stage);
      });

  Future<void> removeIssue(WorkspaceRecord issue) =>
      _withLatest((repo, latest) {
        _row(latest, issue);
        return repo.removeIssue(workspaceId, issue.id);
      });

  Future<void> postNotice(String input) async {
    final text = input.trim();
    if (text.isEmpty) throw EstateInputError.notice;
    await _write((repo) => repo.postNotice(workspaceId, text));
  }

  Future<void> removeNotice(WorkspaceRecord notice) =>
      _withLatest((repo, latest) {
        _row(latest, notice);
        return repo.removeNotice(workspaceId, notice.id);
      });

  WorkspaceRecord _row(EstateSnapshot latest, WorkspaceRecord quote) {
    final row = latest.workspace
        .items(quote.section)
        .where((r) => r.id == quote.id)
        .firstOrNull;
    if (row == null || row.title != quote.title) {
      throw EstateInputError.changed;
    }
    return row;
  }

  /// Reloads, then runs [action] against the latest snapshot; a failure
  /// refreshes the screen so the user sees what changed.
  Future<void> _withLatest(
    Future<EstateSnapshot> Function(EstateSpaceRepository, EstateSnapshot)
    action,
  ) => _write((repo) async {
    final latest = await guardSession(ref, () => repo.load(workspaceId));
    if (!ref.mounted ||
        ref.read(activeLiveWorkspaceProvider)?.id != workspaceId) {
      throw const AccountFailure(NetworkFailureType.forbidden);
    }
    return action(repo, latest);
  }, reconcileOnFailure: true);

  Future<void> _write(
    Future<EstateSnapshot> Function(EstateSpaceRepository) action, {
    bool reconcileOnFailure = false,
  }) async {
    final current = state.asData?.value;
    if (current == null || state.isLoading || current.saving) {
      throw const AccountFailure(NetworkFailureType.conflict);
    }
    final active = ref.read(activeLiveWorkspaceProvider);
    if (active == null ||
        active.id != workspaceId ||
        active.subtype != 'estate') {
      throw const AccountFailure(NetworkFailureType.forbidden);
    }

    final repo = ref.read(estateSpaceRepositoryProvider);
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
