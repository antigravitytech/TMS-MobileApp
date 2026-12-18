import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../authentication/application/account_session.dart';
import '../data/chat_directory.dart';
import '../data/chat_repository.dart';
import '../domain/chat_manage.dart';
import 'chat_shortcuts.dart';

export '../domain/chat_manage.dart';

/// Who is in a conversation and whether I can manage it, for its details.
final chatConversationInfoProvider = FutureProvider.autoDispose
    .family<ChatConversationInfo, String>(
      (ref, id) => guardSession(
        ref,
        () => ref.watch(chatManageRepositoryProvider).info(id),
      ),
      retry: (_, _) => null,
    );

/// The conversation menu's actions. Each refreshes the chat list.
final chatManageProvider = Provider<ChatManage>(ChatManage.new);

class ChatManage {
  ChatManage(this._ref);
  final Ref _ref;

  ChatManageRepository get _repository =>
      _ref.read(chatManageRepositoryProvider);

  Future<void> _run(Future<void> Function() action) async {
    await guardSession(_ref, action);
    _ref.invalidate(chatDirectoryProvider);
  }

  Future<void> markUnread(ChatRow row) =>
      _run(() => _repository.markUnread(row));
  Future<void> hide(ChatRow row) async {
    await _run(() => _repository.hide(row.id));
    unawaited(_ref.read(chatShortcutsProvider).forget(row.id));
  }

  Future<void> delete(ChatRow row) async {
    await _run(() => _repository.delete(row.id));
    unawaited(_ref.read(chatShortcutsProvider).forget(row.id));
  }

  Future<void> report(ChatRow row, ChatReportReason reason, String note) =>
      guardSession(_ref, () => _repository.report(row.id, reason, note: note));

  Future<void> block(String userId) async {
    await _run(() => _repository.block(userId));
    _ref.invalidate(chatBlockedProvider);
  }

  Future<void> unblock(String userId) async {
    await _run(() => _repository.unblock(userId));
    _ref.invalidate(chatBlockedProvider);
  }

  Future<void> addMembers(String conversationId, List<String> userIds) async {
    await _run(() => _repository.addMembers(conversationId, userIds));
    _ref.invalidate(chatConversationInfoProvider(conversationId));
  }

  Future<void> removeMember(String conversationId, String userId) async {
    await _run(() => _repository.removeMember(conversationId, userId));
    _ref.invalidate(chatConversationInfoProvider(conversationId));
  }
}

/// The people I've blocked in this workspace.
final chatBlockedProvider = FutureProvider.autoDispose<List<ChatMember>>(
  (ref) => guardSession(ref, ref.watch(chatManageRepositoryProvider).blocked),
  retry: (_, _) => null,
);

/// Messages matching a search, across my conversations.
final chatMessageSearchProvider = FutureProvider.autoDispose
    .family<List<ChatSearchHit>, String>(
      (ref, query) => query.trim().length < 2
          ? Future.value(const [])
          : guardSession(
              ref,
              () => ref.watch(chatManageRepositoryProvider).search(query),
            ),
      retry: (_, _) => null,
    );

/// Chats with people outside the workspace.
final chatExternalProvider = FutureProvider.autoDispose<List<ChatRow>>(
  (ref) => guardSession(ref, ref.watch(chatManageRepositoryProvider).external),
  retry: (_, _) => null,
);
