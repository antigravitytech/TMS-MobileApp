import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/environment.dart';
import '../../../core/network/network_calls_repository.dart';
import '../../authentication/application/account_session.dart';
import '../domain/poll.dart';
import 'live_polls_repository.dart';
import 'mock_polls_repository.dart';

/// Workspace polls: the live `/poll/` API, or an in-memory preview.
final pollsRepositoryProvider = Provider<PollsRepository>((ref) {
  if (!ref.watch(environmentProvider).isLive) return MockPollsRepository();
  return LivePollsRepository(
    ref.watch(networkCallsRepositoryProvider),
    me: ref.watch(accountSessionProvider.select((account) => account?.id)),
  );
});

abstract interface class PollsRepository {
  /// Every poll the caller can see in [workspaceId], newest first.
  Future<List<Poll>> list(String workspaceId);

  Future<Poll> create(String workspaceId, PollDraft draft);

  /// Replaces the caller's votes on [pollId] with [optionIds].
  Future<Poll> vote(String pollId, Set<String> optionIds);

  /// Closes [pollId], or reopens it when closed; only its creator or a
  /// manager may.
  Future<Poll> close(String pollId);

  Future<void> delete(String pollId);
}
