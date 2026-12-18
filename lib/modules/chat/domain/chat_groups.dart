import 'chat_models.dart';

enum ChatGroupRole { owner, member }

/// Someone in a chat group: their group membership id, user id, role and
/// profile photo.
typedef ChatGroupMember = ({
  String membershipId,
  String userId,
  String name,
  ChatGroupRole role,
  String? photo,
});

/// The "New group" and "Edit group" forms. [memberIds] are user ids.
typedef ChatGroupDraft = ({
  String name,
  String description,
  bool private,
  bool allowMemberChannels,
  List<String> memberIds,
});

/// The "New channel" form. [memberIds] are user ids, for private channels.
typedef ChatChannelDraft = ({
  String name,
  String description,
  bool private,
  List<String> memberIds,
});

/// A chat space that holds channels. The list carries counts; the detail
/// also carries [channels] and [members].
class ChatGroup {
  const ChatGroup({
    required this.id,
    required this.name,
    this.description = '',
    this.color = '',
    this.glyph = '',
    this.private = false,
    this.allowMemberChannels = true,
    this.role,
    this.member = false,
    this.memberCount = 0,
    this.channelCount = 0,
    this.unread = 0,
    this.channels = const [],
    this.members = const [],
  });

  final String id, name, description, color, glyph;
  final bool private, allowMemberChannels;

  /// My role, or null when I'm not in the group.
  final ChatGroupRole? role;
  final bool member;
  final int memberCount, channelCount, unread;
  final List<ChatRow> channels;
  final List<ChatGroupMember> members;

  bool get owner => role == ChatGroupRole.owner;
}

/// Two letters for a group's badge, from its name.
String chatGroupGlyph(String name) {
  final words = name.trim().split(RegExp(r'\s+')).where((w) => w.isNotEmpty);
  final letters = words.length > 1
      ? words.take(2).map((w) => w[0]).join()
      : words.firstOrNull?.substring(0, words.first.length.clamp(0, 2)) ?? '';
  return letters.toUpperCase();
}

/// The badge colours a new group can take, picked from its name.
const chatGroupColors = [
  '#66c0c0',
  '#9184d9',
  '#e0a458',
  '#6fa8dc',
  '#d97b9a',
  '#7cc08a',
];

String chatGroupColor(String name) =>
    chatGroupColors[name.codeUnits.fold(0, (a, b) => a + b) %
        chatGroupColors.length];
