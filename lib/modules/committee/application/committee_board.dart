import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_response.dart';
import '../../authentication/application/account_session.dart';
import '../../authentication/domain/account.dart';
import '../../home/application/live_home.dart';
import '../../workspace/domain/local_workspace.dart';
import '../../workspace/domain/workspace_kind.dart';
import '../data/committee_repository.dart';

enum CommitteeInputError implements Exception {
  title,
  date,
  minutes,
  options,
  existingDecision,
}

typedef CommitteeBoardState = ({LocalWorkspace workspace, bool saving});

final committeeBoardProvider = AsyncNotifierProvider.autoDispose
    .family<CommitteeBoard, CommitteeBoardState, String>(
      CommitteeBoard.new,
      retry: (_, _) => null,
    );

class CommitteeBoard extends AsyncNotifier<CommitteeBoardState> {
  CommitteeBoard(this.workspaceId);

  final String workspaceId;

  @override
  Future<CommitteeBoardState> build() async {
    ref.watch(accountSessionProvider.select((account) => account?.id));
    final repository = ref.watch(committeeRepositoryProvider);
    final workspace = await guardSession(
      ref,
      () => repository.load(workspaceId),
    );
    return (workspace: workspace, saving: false);
  }

  Future<void> add(CommitteeDraft draft) async {
    final title = draft.title.trim();
    if (title.isEmpty) throw CommitteeInputError.title;
    if (draft.section == WorkspaceSection.meetings && draft.date == null) {
      throw CommitteeInputError.date;
    }
    await _write(
      (repository, _) => repository.add(
        workspaceId,
        CommitteeDraft(
          section: draft.section,
          title: title,
          date: draft.date,
          time: draft.time,
          venue: draft.venue.trim(),
          owner: draft.owner.trim(),
          note: draft.note.trim(),
        ),
      ),
    );
  }

  Future<void> setStage(WorkspaceRecord record, int stage) => _write(
    (repository, workspace) => repository.setStatus(
      workspaceId,
      _current(workspace, record),
      switch (stage) {
        1 => WorkspaceStatus.inProgress,
        2 => WorkspaceStatus.done,
        _ => WorkspaceStatus.todo,
      },
    ),
  );

  Future<void> toggleHeld(WorkspaceRecord record) =>
      _write((repository, workspace) {
        final current = _current(workspace, record);
        return repository.setStatus(
          workspaceId,
          current,
          current.status == WorkspaceStatus.done
              ? WorkspaceStatus.todo
              : WorkspaceStatus.done,
        );
      });

  Future<void> remove(WorkspaceRecord record) => _write(
    (repository, workspace) =>
        repository.remove(workspaceId, _current(workspace, record)),
  );

  Future<void> postMinutes(String input) async {
    final text = input.trim();
    if (text.isEmpty) throw CommitteeInputError.minutes;
    await _write((repository, _) => repository.postMinutes(workspaceId, text));
  }

  Future<void> createDecision(String input, String optionLines) async {
    final question = input.trim();
    if (question.isEmpty) throw CommitteeInputError.title;
    final options = [
      for (final line in optionLines.split('\n'))
        if (line.trim().isNotEmpty) line.trim(),
    ];
    final distinct = {for (final option in options) option.toLowerCase()};
    if (options.length < 2 ||
        distinct.length != options.length ||
        options.any((option) => option.contains(','))) {
      throw CommitteeInputError.options;
    }
    await _write((repository, _) async {
      final latest = await guardSession(
        ref,
        () => repository.load(workspaceId),
      );
      final active = ref.mounted ? ref.read(activeLiveWorkspaceProvider) : null;
      if (active == null ||
          active.id != workspaceId ||
          active.subtype != 'committee') {
        throw const AccountFailure(NetworkFailureType.cancelled);
      }
      if (latest.items(WorkspaceSection.decisions).isNotEmpty) {
        state = AsyncData((workspace: latest, saving: false));
        ref.invalidate(liveHomeProvider(active));
        throw CommitteeInputError.existingDecision;
      }
      return repository.createDecision(workspaceId, question, options);
    });
  }

  Future<void> vote(WorkspaceRecord poll, int option) =>
      _write((repository, workspace) async {
        final current = _current(workspace, poll);
        if (current.section != WorkspaceSection.decisions ||
            current.title != poll.title ||
            option < 0 ||
            option >= current.options.length ||
            option >= poll.options.length ||
            current.options[option] != poll.options[option]) {
          throw const AccountFailure(NetworkFailureType.conflict);
        }
        if (current.vote == option) return workspace;
        return repository.vote(workspaceId, option);
      });

  WorkspaceRecord _current(LocalWorkspace workspace, WorkspaceRecord record) =>
      workspace
          .items(record.section)
          .where((row) => row.id == record.id)
          .firstOrNull ??
      (throw const AccountFailure(NetworkFailureType.conflict));

  Future<void> _write(
    Future<LocalWorkspace> Function(CommitteeRepository, LocalWorkspace) action,
  ) async {
    final current = state.asData?.value;
    final active = ref.read(activeLiveWorkspaceProvider);
    if (current == null || state.isLoading || current.saving) {
      throw const AccountFailure(NetworkFailureType.conflict);
    }
    if (active?.id != workspaceId || active?.subtype != 'committee') {
      throw const AccountFailure(NetworkFailureType.forbidden);
    }
    final repository = ref.read(committeeRepositoryProvider);
    final keepAlive = ref.keepAlive();
    state = AsyncData((workspace: current.workspace, saving: true));
    try {
      final result = await guardSession(
        ref,
        () => action(repository, current.workspace),
      );
      if (ref.mounted && ref.read(activeLiveWorkspaceProvider) == active) {
        state = AsyncData((workspace: result, saving: false));
        ref.invalidate(liveHomeProvider(active!));
      }
    } finally {
      if (ref.mounted &&
          state.value?.saving == true &&
          identical(state.value?.workspace, current.workspace)) {
        state = AsyncData((workspace: current.workspace, saving: false));
      }
      keepAlive.close();
    }
  }
}
