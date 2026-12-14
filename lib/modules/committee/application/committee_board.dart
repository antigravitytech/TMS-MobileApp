import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_response.dart';
import '../../../shared/widgets/tms_member_picker.dart' show TmsMember;
import '../../authentication/application/account_session.dart';
import '../../authentication/domain/account.dart';
import '../../home/application/live_home.dart';
import '../../workspace/domain/local_workspace.dart';
import '../../workspace/domain/workspace_kind.dart';
import '../data/committee_repository.dart';

enum CommitteeInputError implements Exception { title, date, minutes }

typedef CommitteeBoardState = ({LocalWorkspace workspace, bool saving});

/// Active members, for the action item owner picker and owner names.
final committeeMembersProvider = FutureProvider.autoDispose
    .family<List<TmsMember>, String>(
      (ref, workspaceId) => guardSession(
        ref,
        () => ref.read(committeeRepositoryProvider).members(workspaceId),
      ),
      retry: (_, _) => null,
    );

/// Lines of minutes that give someone a job, such as "Chinwe to get
/// quotes by Saturday.": the job (without a closing full stop) and who.
List<({String title, String owner})> committeeJobs(String minutes) => [
  for (final line in minutes.split('\n'))
    if (RegExp(r'^\s*(\S+) to \S').firstMatch(line) case final match?)
      (title: line.trim().replaceAll(RegExp(r'\.$'), ''), owner: match[1]!),
];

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

  Future<void> remove(WorkspaceRecord record) => _write(
    (repository, workspace) =>
        repository.remove(workspaceId, _current(workspace, record)),
  );

  /// Posts the minutes; with [createActions] each line that gives someone
  /// a job ("Chinwe to get quotes") also becomes an action item. Returns
  /// how many action items were added.
  Future<int> postMinutes(String input, {bool createActions = false}) async {
    final text = input.trim();
    if (text.isEmpty) throw CommitteeInputError.minutes;
    final owners = createActions ? await _ownerIds() : const <String, String>{};
    var added = 0;
    await _write((repository, workspace) async {
      var latest = await repository.postMinutes(workspaceId, text);
      if (createActions) {
        (latest, added) = await _addJobs(repository, latest, text, owners);
      }
      return latest;
    });
    return added;
  }

  /// Turns posted [minutes] into action items, skipping jobs already on
  /// the list. Returns how many were added.
  Future<int> actionsFromMinutes(WorkspaceRecord minutes) async {
    final text = minutes.notes.isNotEmpty ? minutes.notes : minutes.title;
    if (committeeJobs(text).isEmpty) return 0;
    final owners = await _ownerIds();
    var added = 0;
    await _write((repository, workspace) async {
      final (latest, count) = await _addJobs(
        repository,
        workspace,
        text,
        owners,
      );
      added = count;
      return latest;
    });
    return added;
  }

  Future<(LocalWorkspace, int)> _addJobs(
    CommitteeRepository repository,
    LocalWorkspace workspace,
    String text,
    Map<String, String> owners,
  ) async {
    final existing = {
      for (final action in workspace.items(WorkspaceSection.actions))
        action.title.toLowerCase(),
    };
    var latest = workspace;
    var added = 0;
    for (final job in committeeJobs(text)) {
      if (!existing.add(job.title.toLowerCase())) continue;
      latest = await repository.add(
        workspaceId,
        CommitteeDraft(
          section: WorkspaceSection.actions,
          title: job.title,
          owner: owners[job.owner.toLowerCase()] ?? job.owner,
        ),
      );
      added++;
    }
    return (latest, added);
  }

  /// Members' user ids by lower-case first name, so "Chinwe to …" is
  /// assigned to Chinwe. Without the member list the name is kept.
  Future<Map<String, String>> _ownerIds() async {
    try {
      final people = await guardSession(
        ref,
        () => ref.read(committeeRepositoryProvider).members(workspaceId),
      );
      return {
        for (final person in people)
          person.name.split(' ').first.toLowerCase(): person.id,
      };
    } on Exception {
      return const {};
    }
  }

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
