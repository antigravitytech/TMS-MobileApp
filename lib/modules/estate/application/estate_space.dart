import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_response.dart';
import '../../authentication/application/account_session.dart';
import '../../authentication/domain/account.dart';
import '../../home/application/live_home.dart';
import '../../workspace/domain/local_workspace.dart';
import '../../workspace/domain/workspace_amount.dart';
import '../../workspace/domain/workspace_kind.dart';
import '../data/estate_space_repository.dart';

enum EstateInputError implements Exception {
  house,
  amount,
  changed,
  issue,
  notice,
  question,
  options,
  existingPoll,
}

typedef EstateSpaceState = ({EstateSnapshot snapshot, bool saving});

final estateSpaceProvider = AsyncNotifierProvider.autoDispose
    .family<EstateSpace, EstateSpaceState, String>(
      EstateSpace.new,
      retry: (_, _) => null,
    );

/// Live Estate levies, facility issues, notices and poll.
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

  Future<void> addLevy(String house, String amount) async {
    final name = house.trim();
    if (name.isEmpty) throw EstateInputError.house;
    final kobo = parseWorkspaceAmount(amount);
    if (kobo == null || kobo <= 0) throw EstateInputError.amount;
    await _write((repo) => repo.addLevy(workspaceId, name, kobo));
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

  Future<void> addIssue(String input) async {
    final title = input.trim();
    if (title.isEmpty) throw EstateInputError.issue;
    await _write((repo) => repo.addIssue(workspaceId, title));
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

  /// Starts the estate poll; [optionLines] holds one option per line. The
  /// API takes them comma-separated, so options may not contain commas.
  Future<void> createPoll(String input, String optionLines) async {
    final question = input.trim();
    if (question.isEmpty) throw EstateInputError.question;
    final options = [
      for (final line in optionLines.split('\n'))
        if (line.trim().isNotEmpty) line.trim(),
    ];
    final distinct = {for (final option in options) option.toLowerCase()};
    if (options.length < 2 ||
        options.length > 8 ||
        distinct.length != options.length ||
        options.any((option) => option.contains(','))) {
      throw EstateInputError.options;
    }
    await _withLatest((repo, latest) {
      if (latest.workspace.items(WorkspaceSection.poll).isNotEmpty) {
        throw EstateInputError.existingPoll;
      }
      return repo.createPoll(workspaceId, question, options);
    });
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
