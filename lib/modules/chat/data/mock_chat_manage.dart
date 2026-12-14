part of 'chat_repository.dart';

/// The local preview has no server conversations to manage.
class MockChatManage implements ChatManageRepository {
  const MockChatManage();

  static Future<T> _soon<T>(T value) =>
      Future.delayed(const Duration(milliseconds: 200), () => value);

  @override
  Future<ChatConversationInfo> info(String conversationId) => _soon(
    ChatConversationInfo(
      row: ChatRow(initials: '', color: '', name: '', id: conversationId),
    ),
  );
  @override
  Future<void> markUnread(ChatRow row) => _soon(null);
  @override
  Future<void> hide(String conversationId) => _soon(null);
  @override
  Future<void> delete(String conversationId) => _soon(null);
  @override
  Future<void> addMembers(String conversationId, List<String> userIds) =>
      _soon(null);
  @override
  Future<void> removeMember(String conversationId, String userId) =>
      _soon(null);
  @override
  Future<void> report(
    String conversationId,
    ChatReportReason reason, {
    String note = '',
  }) => _soon(null);
  @override
  Future<void> block(String userId) => _soon(null);
  @override
  Future<void> unblock(String userId) => _soon(null);
  @override
  Future<List<ChatMember>> blocked() => _soon(const []);
  @override
  Future<List<ChatSearchHit>> search(String query) => _soon(const []);
  @override
  Future<List<ChatRow>> external() => _soon(const []);
}
