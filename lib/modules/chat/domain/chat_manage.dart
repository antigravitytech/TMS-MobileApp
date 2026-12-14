import 'chat_models.dart';

/// Why a chat is reported to the Sabi Pipu team, with its API value.
enum ChatReportReason { spam, harassment, inappropriate, other }

/// `get-conversation`: who is in it and whether I can manage it.
class ChatConversationInfo {
  const ChatConversationInfo({
    required this.row,
    this.members = const [],
    this.canManage = false,
    this.me = '',
  });

  final ChatRow row;
  final List<ChatMember> members;
  final bool canManage;

  /// My user id, so I'm not offered to remove myself.
  final String me;
}

/// One message found by `search-messages`, with where it was said.
class ChatSearchHit {
  const ChatSearchHit({
    required this.conversationId,
    required this.place,
    required this.body,
    required this.sender,
    this.at,
  });

  final String conversationId, place, body, sender;
  final DateTime? at;
}
