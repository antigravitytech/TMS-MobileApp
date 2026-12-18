import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../authentication/application/account_session.dart';
import '../data/chat_directory.dart';
import '../data/chat_repository.dart';
import 'chat_shortcuts.dart';

/// `image`, `video`, `audio`, `pdf` or `document`, from a file name, for
/// files shown before the server has stored them.
String chatAttachmentKind(String name) {
  final ext = name.split('.').last.toLowerCase();
  return switch (ext) {
    'png' || 'jpg' || 'jpeg' || 'gif' || 'webp' || 'heic' => 'image',
    'mp4' || 'mov' || 'webm' || 'm4v' => 'video',
    'mp3' || 'm4a' || 'aac' || 'wav' || 'ogg' || 'opus' => 'audio',
    'pdf' => 'pdf',
    _ => 'document',
  };
}

/// `@` people and `#` task suggestions for what's typed after the trigger.
final chatMentionSuggestionsProvider = FutureProvider.autoDispose
    .family<List<ChatMember>, String>(
      (ref, query) => guardSession(
        ref,
        () => ref.watch(chatRepositoryProvider).members(query),
      ),
      retry: (_, _) => null,
    );

final chatTaskSuggestionsProvider = FutureProvider.autoDispose
    .family<List<ChatTaskBrief>, String>(
      (ref, query) => guardSession(
        ref,
        () => ref.watch(chatRepositoryProvider).tasks(query),
      ),
      retry: (_, _) => null,
    );

/// Assignees and projects for "Create a task from chat".
final chatTaskOptionsProvider = FutureProvider.autoDispose<ChatTaskOptions>(
  (ref) =>
      guardSession(ref, () => ref.watch(chatRepositoryProvider).taskOptions()),
  retry: (_, _) => null,
);

/// Who reviews a task for an assignee and optional project.
final chatTaskApproverProvider = FutureProvider.autoDispose
    .family<String?, ({String assigneeId, String? projectId})>(
      (ref, target) => guardSession(
        ref,
        () => ref
            .watch(chatRepositoryProvider)
            .approver(target.assigneeId, projectId: target.projectId),
      ),
      retry: (_, _) => null,
    );

final conversationDetailProvider = FutureProvider.autoDispose
    .family<ChatRow, ({String id, String workspaceId})>((ref, target) {
      final repo = ref.watch(chatRepositoryProvider);
      return guardSession(
        ref,
        () => repo.conversation(target.id, workspaceId: target.workspaceId),
      );
    }, retry: (_, _) => null);

/// A server conversation's messages, oldest first. It marks the newest
/// message read and polls for new ones while open.
final chatThreadProvider = AsyncNotifierProvider.autoDispose
    .family<ChatThread, List<ChatMessage>, String>(
      ChatThread.new,
      retry: (_, _) => null,
    );

class ChatThread extends AsyncNotifier<List<ChatMessage>> {
  ChatThread(this.conversationId);
  final String conversationId;
  String? _readUpTo;

  ChatRepository get _repository => ref.read(chatRepositoryProvider);

  @override
  Future<List<ChatMessage>> build() async {
    final repository = ref.watch(chatRepositoryProvider);
    if (repository.threadPolling case final every?) {
      final timer = Timer.periodic(every, (_) => _poll());
      ref.onDispose(timer.cancel);
    }
    final messages = await _session(() => repository.messages(conversationId));
    unawaited(_markRead(messages));
    return messages;
  }

  /// Reloads now, for example after a thread reply changed a root's count.
  Future<void> refresh() => _poll();

  Future<void> _poll() async {
    final current = state.value;
    if (current == null || state.isLoading) return;
    try {
      final latest = await _repository.messages(conversationId);
      if (!ref.mounted) return;
      state = AsyncData(_merge(current, latest));
      unawaited(_markRead(latest));
    } catch (_) {
      // The next poll tries again; a lasting failure shows on reopen.
    }
  }

  /// Keeps older loaded messages and takes the server's copy of the rest.
  static List<ChatMessage> _merge(
    List<ChatMessage> current,
    List<ChatMessage> latest,
  ) {
    final ids = {for (final m in latest) m.id};
    return [...current.where((m) => !ids.contains(m.id)), ...latest]
      ..sort((a, b) => a.at.compareTo(b.at));
  }

  Future<void> _markRead(List<ChatMessage> messages) async {
    final newest = messages.where((m) => !m.local).lastOrNull?.id;
    if (newest == null || newest == _readUpTo) return;
    _readUpTo = newest;
    try {
      await _repository.markRead(conversationId, newest);
      if (ref.mounted) ref.invalidate(chatDirectoryProvider);
    } catch (_) {
      _readUpTo = null;
    }
  }

  var _drafts = 0;

  /// Shows [message] at once as sending, then swaps in the server's copy,
  /// or marks it failed so it can be retried.
  Future<void> send(ChatOutgoing message) async {
    if (message.text.trim().isEmpty && message.attachments.isEmpty) return;
    final draft = ChatMessage(
      id: 'local-${_drafts++}',
      body: message.text.trim(),
      sender: '',
      mine: true,
      at: DateTime.now(),
      delivery: ChatDelivery.sending,
      outgoing: message,
      quote: message.replyTo,
      attachments: [
        for (final f in message.attachments)
          ChatAttachment(
            name: f.name,
            kind: chatAttachmentKind(f.name),
            size: f.size,
            path: f.path,
          ),
      ],
    );
    state = AsyncData(_merge(state.value ?? const [], [draft]));
    await _deliver(draft);
  }

  Future<void> retry(ChatMessage draft) async {
    if (draft.delivery != ChatDelivery.failed) return;
    _swap(draft.id, draft.withDelivery(ChatDelivery.sending));
    await _deliver(draft);
  }

  Future<void> _deliver(ChatMessage draft) async {
    try {
      final sent = await _session(
        () => _repository.send(
          conversationId,
          draft.outgoing ?? ChatOutgoing(draft.body),
        ),
      );
      if (!ref.mounted) return;
      _swap(draft.id, sent);
      _readUpTo = sent.id;
      ref.invalidate(chatDirectoryProvider);
      unawaited(
        ref
            .read(chatShortcutsProvider)
            .touch(conversationId, messageId: sent.id),
      );
    } catch (_) {
      if (ref.mounted) _swap(draft.id, draft.withDelivery(ChatDelivery.failed));
      rethrow;
    }
  }

  void _swap(String id, ChatMessage message) {
    final current = state.value ?? const [];
    state = AsyncData(
      _merge(
        [
          for (final m in current)
            if (m.id != id) m,
        ],
        [message],
      ),
    );
  }

  Future<void> toggleHeart(ChatMessage message) async {
    final updated = await _session(() => _repository.toggleHeart(message));
    final current = state.value;
    if (!ref.mounted || current == null) return;
    state = AsyncData([
      for (final m in current) m.id == updated.id ? updated : m,
    ]);
  }

  void _replace(ChatMessage updated) {
    final current = state.value;
    if (!ref.mounted || current == null) return;
    state = AsyncData([
      for (final m in current) m.id == updated.id ? updated : m,
    ]);
  }

  Future<void> react(ChatMessage message, String emoji) async =>
      _replace(await _session(() => _repository.react(message, emoji)));

  Future<void> pin(ChatMessage message) async {
    _replace(
      await _session(() => _repository.pin(message, pinned: !message.pinned)),
    );
    ref.invalidate(chatPinnedProvider(conversationId));
  }

  Future<void> edit(ChatMessage message, String body) async =>
      _replace(await _session(() => _repository.edit(message, body)));

  Future<void> delete(ChatMessage message) async {
    await _session(() => _repository.delete(message));
    final current = state.value;
    if (!ref.mounted || current == null) return;
    state = AsyncData([
      for (final m in current)
        if (m.id != message.id) m,
    ]);
  }

  /// Creates a task from the chat and adds its card to the feed.
  Future<void> createTask(ChatTaskDraft draft) async {
    final card = await _session(
      () => _repository.createTask(conversationId, draft),
    );
    if (!ref.mounted) return;
    state = AsyncData(_merge(state.value ?? const [], [card]));
    ref.invalidate(chatDirectoryProvider);
  }

  /// Posts a poll, then reloads so its message appears.
  Future<void> createPoll(ChatPollDraft draft) async {
    await _session(() => _repository.createPoll(conversationId, draft));
    await _poll();
    if (ref.mounted) ref.invalidate(chatDirectoryProvider);
  }

  /// Toggles [optionId] on the poll in [message] and saves my votes.
  Future<void> vote(ChatMessage message, String optionId) async {
    final poll = message.poll;
    if (poll == null || poll.closed) return;
    final votes = poll.multiple ? {...poll.myVotes} : <String>{};
    if (!votes.remove(optionId)) votes.add(optionId);
    final updated = await _session(() => _repository.vote(poll, votes));
    if (!ref.mounted) return;
    _swap(message.id, message.withPoll(updated));
  }

  Future<T> _session<T>(Future<T> Function() operation) =>
      guardSession(ref, operation);
}

/// A conversation's pinned messages.
final chatPinnedProvider = FutureProvider.autoDispose
    .family<List<ChatMessage>, String>(
      (ref, id) => guardSession(
        ref,
        () => ref.watch(chatRepositoryProvider).pinnedMessages(id),
      ),
      retry: (_, _) => null,
    );

/// Files shared in a conversation, with who shared them.
final chatFilesProvider = FutureProvider.autoDispose
    .family<List<(ChatAttachment, String)>, String>(
      (ref, id) =>
          guardSession(ref, () => ref.watch(chatRepositoryProvider).files(id)),
      retry: (_, _) => null,
    );
