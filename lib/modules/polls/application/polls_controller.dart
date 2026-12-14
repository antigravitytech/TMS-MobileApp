import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/environment.dart';
import '../../../core/network/api_response.dart';
import '../../authentication/application/account_session.dart';
import '../../authentication/domain/account.dart';
import '../../chat/application/chat_directory.dart';
import '../../home/application/live_home.dart';
import '../data/mock_polls_repository.dart' show mockPollRoom;
import '../data/polls_repository.dart';
import '../domain/poll.dart';

/// The workspace's polls, newest first. Each change answers with the poll
/// as the server now has it, so the list updates without a reload.
final pollsProvider = AsyncNotifierProvider.autoDispose
    .family<PollsController, List<Poll>, String>(
      PollsController.new,
      retry: (_, _) => null,
    );

/// Group chats and channels a new poll can be posted in. Empty when the
/// inbox can't load, so the form still works without it.
final pollRoomsProvider = FutureProvider.autoDispose<List<PollRoom>>((
  ref,
) async {
  final ChatDirectory inbox;
  try {
    inbox = await ref.watch(chatDirectoryProvider.future);
  } on Object {
    return const [];
  }
  if (!ref.watch(environmentProvider).isLive) {
    // Preview rows have no server id: offer the workspace channel and the
    // groups by name so the mock form can be tried.
    return [
      if (inbox.pinned case final everyone?)
        (
          id: '$mockPollRoom${everyone.name}',
          name: everyone.name,
          channel: true,
        ),
      for (final group in inbox.groups)
        (id: '$mockPollRoom${group.name}', name: group.name, channel: false),
    ];
  }
  final seen = <String>{};
  return [
    for (final row in [?inbox.pinned, ...inbox.recent, ...inbox.groups])
      if (row.id.isNotEmpty &&
          (row.kind == 'group' || row.kind == 'channel') &&
          seen.add(row.id))
        (id: row.id, name: row.name, channel: row.kind == 'channel'),
  ];
});

class PollsController extends AsyncNotifier<List<Poll>> {
  PollsController(this.workspaceId);

  final String workspaceId;
  bool _saving = false;

  PollsRepository get _repository => ref.read(pollsRepositoryProvider);

  @override
  Future<List<Poll>> build() {
    ref.watch(accountSessionProvider.select((account) => account?.id));
    final repository = ref.watch(pollsRepositoryProvider);
    return guardSession(ref, () => repository.list(workspaceId));
  }

  Future<void> refresh() async {
    if (_saving) return;
    final next = await AsyncValue.guard(
      () => guardSession(ref, () => _repository.list(workspaceId)),
    );
    if (ref.mounted && !next.hasError) state = next;
  }

  /// Validates [draft] and creates the poll; throws [PollInputError] for
  /// a missing question or options.
  Future<Poll> create(PollDraft draft) async {
    final valid = validPollDraft(draft);
    final poll = await _write(() => _repository.create(workspaceId, valid));
    _replace(poll, insert: true);
    return poll;
  }

  /// Votes for [optionIds] on [poll]; a single-choice poll takes one.
  Future<void> vote(Poll poll, Set<String> optionIds) async {
    if (poll.closed || optionIds.isEmpty) return;
    if (!poll.multiple && optionIds.length > 1) return;
    _replace(await _write(() => _repository.vote(poll.id, optionIds)));
  }

  Future<void> close(Poll poll) async =>
      _replace(await _write(() => _repository.close(poll.id)));

  Future<void> delete(Poll poll) async {
    await _write(() => _repository.delete(poll.id));
    final list = state.value;
    if (ref.mounted && list != null) {
      state = AsyncData([
        for (final p in list)
          if (p.id != poll.id) p,
      ]);
    }
  }

  void _replace(Poll poll, {bool insert = false}) {
    final list = state.value;
    if (!ref.mounted || list == null) return;
    final known = list.any((p) => p.id == poll.id);
    state = AsyncData([
      if (insert && !known) poll,
      for (final p in list) p.id == poll.id ? poll : p,
    ]);
  }

  Future<T> _write<T>(Future<T> Function() action) async {
    if (_saving) throw const AccountFailure(NetworkFailureType.conflict);
    _saving = true;
    final keepAlive = ref.keepAlive();
    try {
      final result = await guardSession(ref, action);
      // Home's tiles show the newest poll and its leader.
      final active = ref.mounted ? ref.read(activeLiveWorkspaceProvider) : null;
      if (active != null && active.id == workspaceId) {
        ref.invalidate(liveHomeProvider(active));
      }
      return result;
    } finally {
      _saving = false;
      keepAlive.close();
    }
  }
}
