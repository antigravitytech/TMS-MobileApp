import 'chat_shortcuts.dart';
import 'chat_unread.dart';
import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../authentication/application/account_session.dart';
import '../../authentication/domain/account.dart';
import '../domain/chat_models.dart';
import '../data/chat_repository.dart';

export '../domain/chat_models.dart';

/// The Chat inbox for the active workspace. Live inboxes refresh on the
/// repository's polling interval.
final chatDirectoryProvider = AsyncNotifierProvider<ChatInbox, ChatDirectory>(
  ChatInbox.new,
  retry: (_, _) => null,
);

class ChatInbox extends AsyncNotifier<ChatDirectory> {
  bool _refreshing = false;

  @override
  Future<ChatDirectory> build() async {
    final repository = ref.watch(chatRepositoryProvider);
    if (repository.inboxPolling case final every?) {
      final timer = Timer.periodic(every, (_) => unawaited(refresh()));
      ref.onDispose(timer.cancel);
    }
    final inbox = await guardSession(ref, repository.inbox);
    if (ref.mounted) {
      ref.invalidate(chatUnreadProvider);
      unawaited(ref.read(chatShortcutsProvider).syncInbox(inbox));
    }
    return inbox;
  }

  Future<void> refresh() async {
    if (state.isLoading || _refreshing) return;
    if (state.hasError) {
      ref.invalidateSelf();
      return;
    }

    _refreshing = true;
    final repository = ref.read(chatRepositoryProvider);
    final previous = state;
    try {
      final directory = await guardSession(ref, repository.inbox);
      if (ref.mounted &&
          identical(ref.read(chatRepositoryProvider), repository) &&
          identical(state, previous)) {
        state = AsyncData(directory);
        ref.invalidate(chatUnreadProvider);
        unawaited(ref.read(chatShortcutsProvider).syncInbox(directory));
      }
    } on AccountFailure {
      // Keep the visible inbox if a background refresh fails.
    } finally {
      _refreshing = false;
    }
  }
}
