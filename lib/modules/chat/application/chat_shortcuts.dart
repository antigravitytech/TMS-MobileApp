import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/environment.dart';
import '../../../core/services/share_target_service.dart';
import '../../authentication/application/account_session.dart';
import '../../home/application/live_home.dart';
import '../data/chat_repository.dart';
import '../domain/chat_models.dart';
import 'chat_shortcut_avatar.dart';

/// Draws a chat's share-sheet picture as base64 PNG, or null.
final chatShortcutAvatarProvider = Provider<Future<String?> Function(ChatRow)>(
  (ref) => renderChatShortcutAvatar,
);

/// Keeps the system share sheet's people row in step with chat: the chats
/// with the newest messages are offered there, and deleted ones withdrawn.
/// A new account starts with an empty row.
final chatShortcutsProvider = Provider<ChatShortcuts>((ref) {
  final shortcuts = ChatShortcuts(ref);
  ref.listen(accountSessionProvider.select((account) => account?.id), (
    previous,
    next,
  ) {
    if (previous != null && previous != next) unawaited(shortcuts.clear());
  });
  return shortcuts;
});

class ChatShortcuts {
  ChatShortcuts(this._ref);
  final Ref _ref;

  /// How many chats the inbox offers at once. The share sheet shows the
  /// top few; Android keeps the rest for its launcher shortcuts menu.
  static const limit = 8;

  /// Shortcut id → newest message it was published for.
  final _published = <String, String>{};
  final _rows = <String, ChatRow>{};

  /// A chat's shortcut id. Conversations belong to a workspace, so the id
  /// carries both.
  static String shortcutId(String workspaceId, String conversationId) =>
      '$workspaceId:$conversationId';

  static ({String workspaceId, String conversationId})? parse(String id) {
    final split = id.indexOf(':');
    if (split <= 0 || split == id.length - 1) return null;
    return (
      workspaceId: id.substring(0, split),
      conversationId: id.substring(split + 1),
    );
  }

  /// People, groups and channels; not task threads or blocked people.
  static bool shareable(ChatRow row) =>
      row.id.isNotEmpty &&
      !row.blockedByMe &&
      const {'dm', 'group', 'channel'}.contains(row.kind);

  bool get _live => _ref.read(environmentProvider).isLive;
  ShareTargetService get _service => _ref.read(shareTargetServiceProvider);

  /// Offers the inbox's most recent chats and withdraws chats that left it.
  Future<void> syncInbox(ChatDirectory inbox) async {
    if (!_live) return;
    final rows = [?inbox.pinned, ...inbox.recent, ...inbox.groups];
    final present = <String>{
      for (final row in [...rows, ...inbox.tasks])
        if (row.id.isNotEmpty) shortcutId(inbox.workspace, row.id),
    };
    for (final row in rows) {
      if (row.id.isNotEmpty) _rows[shortcutId(inbox.workspace, row.id)] = row;
    }
    final recent = rows.where(shareable).toList()
      ..sort((a, b) => (b.at ?? DateTime(0)).compareTo(a.at ?? DateTime(0)));
    // Oldest first, so the newest chat is the last one used and ranks top.
    for (final row in recent.take(limit).toList().reversed) {
      await _publish(inbox.workspace, row, row.lastMessageId);
    }
    for (final key in _published.keys.toList()) {
      if (parse(key)?.workspaceId != inbox.workspace) continue;
      final row = _rows[key];
      if (!present.contains(key) || (row != null && !shareable(row))) {
        await _forget(key);
      }
    }
  }

  /// Ranks a chat up after a message was sent or received in it.
  Future<void> touch(
    String conversationId, {
    String? workspaceId,
    String? messageId,
  }) async {
    if (!_live || conversationId.isEmpty) return;
    final workspace = workspaceId ?? _ref.read(activeLiveWorkspaceProvider)?.id;
    if (workspace == null) return;
    final key = shortcutId(workspace, conversationId);
    if (messageId != null && _published[key] == messageId) return;
    final row = _rows[key] ?? await _load(conversationId, workspace);
    if (row == null) return;
    _rows[key] = row;
    if (!shareable(row)) return;
    await _publish(workspace, row, messageId ?? row.lastMessageId);
  }

  Future<ChatRow?> _load(String conversationId, String workspace) async {
    try {
      return await guardSession(
        _ref,
        () => _ref
            .read(chatRepositoryProvider)
            .conversation(conversationId, workspaceId: workspace),
      );
    } catch (_) {
      return null;
    }
  }

  /// Withdraws a chat that was deleted, hidden or left.
  Future<void> forget(String conversationId, {String? workspaceId}) async {
    final workspace = workspaceId ?? _ref.read(activeLiveWorkspaceProvider)?.id;
    if (workspace == null || conversationId.isEmpty) return;
    await _forget(shortcutId(workspace, conversationId));
  }

  Future<void> forgetShortcut(String shortcutId) => _forget(shortcutId);

  /// Withdraws every chat, for sign-out or a change of account.
  Future<void> clear() async {
    _published.clear();
    _rows.clear();
    await _service.removeAllContactShortcuts();
  }

  Future<void> _publish(String workspace, ChatRow row, String messageId) async {
    final key = shortcutId(workspace, row.id);
    if (_published[key] == messageId) return;
    _published[key] = messageId;
    String? avatar;
    try {
      avatar = await _ref.read(chatShortcutAvatarProvider)(row);
    } catch (_) {
      // The platform shows the app icon instead.
    }
    await _service.publishContactShortcut(
      contactId: key,
      shortName: row.kind == 'dm' ? row.name.split(' ').first : row.name,
      fullName: row.name,
      avatarUrlOrBase64: avatar,
      group: row.kind != 'dm',
    );
  }

  Future<void> _forget(String key) async {
    _published.remove(key);
    _rows.remove(key);
    await _service.removeContactShortcut(key);
  }
}
