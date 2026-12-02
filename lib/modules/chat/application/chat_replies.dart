import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../authentication/application/account_session.dart';
import '../data/chat_repository.dart';
import '../domain/chat_models.dart';
import 'chat_thread.dart';

/// Which thread: the conversation and its root message.
typedef ChatThreadKey = ({String conversationId, String rootId});

/// A thread's replies, oldest first, while its sheet is open.
final chatRepliesProvider = AsyncNotifierProvider.autoDispose
    .family<ChatReplies, List<ChatMessage>, ChatThreadKey>(
      ChatReplies.new,
      retry: (_, _) => null,
    );

class ChatReplies extends AsyncNotifier<List<ChatMessage>> {
  ChatReplies(this.key);
  final ChatThreadKey key;

  @override
  Future<List<ChatMessage>> build() => guardSession(
    ref,
    () => ref.watch(chatRepositoryProvider).threadReplies(key.rootId),
  );

  /// Posts [text] in the thread, adds it to the replies, and reloads the
  /// conversation so the root's reply count updates.
  Future<void> send(String text, {bool alsoToChannel = false}) async {
    final body = text.trim();
    if (body.isEmpty) return;
    final sent = await guardSession(
      ref,
      () => ref
          .read(chatRepositoryProvider)
          .send(
            key.conversationId,
            ChatOutgoing(
              body,
              threadRootId: key.rootId,
              alsoToChannel: alsoToChannel,
            ),
          ),
    );
    if (!ref.mounted) return;
    state = AsyncData([...?state.value, sent]);
    await ref.read(chatThreadProvider(key.conversationId).notifier).refresh();
  }

  /// Toggles [emoji] on a reply.
  Future<void> react(ChatMessage reply, String emoji) async {
    final updated = await guardSession(
      ref,
      () => ref.read(chatRepositoryProvider).react(reply, emoji),
    );
    if (!ref.mounted) return;
    state = AsyncData([
      for (final m in state.value ?? const <ChatMessage>[])
        m.id == updated.id ? updated : m,
    ]);
  }
}
