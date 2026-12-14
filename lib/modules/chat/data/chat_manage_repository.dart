part of 'chat_repository.dart';

final chatManageRepositoryProvider = Provider<ChatManageRepository>((ref) {
  final chat = ref.watch(chatRepositoryProvider);
  return chat is LiveChatRepository
      ? LiveChatManage(chat)
      : const MockChatManage();
});

/// Managing a conversation, as the web's conversation menu and side panel
/// do: unread, hide, members, report, block and delete, plus message
/// search and chats with people outside the workspace.
abstract interface class ChatManageRepository {
  Future<ChatConversationInfo> info(String conversationId);

  /// Marks the conversation unread from its newest message.
  Future<void> markUnread(ChatRow row);

  /// Takes it off my list until a new message arrives.
  Future<void> hide(String conversationId);

  /// Deletes a direct message for me, or leaves a group chat.
  Future<void> delete(String conversationId);
  Future<void> addMembers(String conversationId, List<String> userIds);
  Future<void> removeMember(String conversationId, String userId);

  Future<void> report(
    String conversationId,
    ChatReportReason reason, {
    String note,
  });
  Future<void> block(String userId);
  Future<void> unblock(String userId);

  /// The people I've blocked in this workspace.
  Future<List<ChatMember>> blocked();

  Future<List<ChatSearchHit>> search(String query);

  /// Chats with people outside the workspace, across workspaces.
  Future<List<ChatRow>> external();
}
