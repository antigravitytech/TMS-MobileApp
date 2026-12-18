import '../../workspace/domain/workspace_kind.dart';
import 'chat_content.dart';

export 'chat_content.dart';
export 'chat_groups.dart';

typedef Json = Map<String, dynamic>;

/// A conversation in the inbox (or a person to open one with).
///
/// Mock rows carry ready-made display strings. Live rows also carry the
/// conversation [id] and the time of the last message in [at].
class ChatRow {
  const ChatRow({
    required this.initials,
    required this.color,
    required this.name,
    this.preview = '',
    this.time = '',
    this.badge = '',
    this.online = false,
    this.id = '',
    this.at,
    this.pinned = false,
    this.notify = ChatNotify.all,
    this.kind = '',
    this.peerId = '',
    this.lastMessageId = '',
    this.external = false,
    this.blockedByMe = false,
    this.photo,
  });
  factory ChatRow.fromJson(Json row) => ChatRow(
    initials: row['initials'],
    color: row['color'],
    name: row['name'],
    preview: row['preview'],
    time: row['time'],
    badge: row['badge'],
    online: row['online'],
  );
  final String initials, color, name, preview, time;

  /// An unread count, or `@` when someone mentioned me.
  final String badge;
  final bool online;

  /// The server conversation id; empty for the prototype's local threads.
  final String id;
  final DateTime? at;

  /// My pin and notification choice for a server conversation.
  final bool pinned;
  final ChatNotify notify;

  /// `dm`, `group`, `channel` or `task`; empty for prototype rows.
  final String kind;

  /// The other person in a direct message, and the newest message's id.
  final String peerId, lastMessageId;

  /// Includes someone outside the workspace; I blocked the other person.
  final bool external, blockedByMe;

  /// The other person's profile photo in a direct message.
  final String? photo;
}

/// Someone who can be messaged.
class ChatContact {
  const ChatContact(
    this.initials,
    this.color,
    this.name,
    this.role,
    this.online, {
    this.id = '',
    this.photo,
  });
  factory ChatContact.fromList(List row) => ChatContact(
    row[0],
    row[1],
    row[2],
    row.length > 3 ? row[3] : '',
    row.length <= 4 || row[4] == 1,
  );
  final String initials, color, name, role, id;
  final bool online;

  /// Their profile photo, when they have one.
  final String? photo;
  ChatRow get row => ChatRow(
    initials: initials,
    color: color,
    name: name,
    online: online,
    photo: photo,
  );
}

/// An incoming chat request from someone outside the workspace.
class ChatRequest {
  const ChatRequest({
    required this.row,
    required this.role,
    required this.detail,
    this.id = '',
    this.note = 'chat.request_note',
    this.accepted = 'chat.request_accepted',
  });

  /// Conversation id of the pending request.
  final String id;
  final ChatRow row;

  /// A copy key in the prototype, the requester's job title when live.
  final String role;
  final String detail;

  /// Copy keys: the privacy note under the buttons and the accepted toast
  /// (which may use `{name}`).
  final String note, accepted;
}

/// Where one of my messages is. The API has no per-device delivery receipt,
/// so a message the server stored counts as delivered.
enum ChatDelivery { sending, failed, delivered, seen }

/// One emoji's reactions on a message.
typedef ChatReaction = ({String emoji, int count, bool mine});

/// What a conversation notifies me about.
enum ChatNotify { all, mentions, muted }

/// A message in a server conversation.
class ChatMessage {
  const ChatMessage({
    required this.id,
    required this.body,
    required this.sender,
    required this.mine,
    required this.at,
    this.system = false,
    this.hearts = 0,
    this.hearted = false,
    this.delivery = ChatDelivery.delivered,
    this.seenBy = 0,
    this.attachments = const [],
    this.task,
    this.poll,
    this.outgoing,
    this.reactions = const [],
    this.pinned = false,
    this.edited = false,
    this.quote,
    this.thread,
  });
  final String id, body, sender;

  /// The message this one quotes, and, on a thread root, its replies.
  final ChatQuote? quote;
  final ChatThreadSummary? thread;

  /// Every emoji reaction, including hearts.
  final List<ChatReaction> reactions;
  final bool pinned, edited;
  final bool mine, system, hearted;
  final DateTime at;

  /// How many ❤️ reactions, and whether one is mine.
  final int hearts;

  /// For my messages: sending, failed, delivered or seen, and by how many.
  final ChatDelivery delivery;
  final int seenBy;

  final List<ChatAttachment> attachments;

  /// The task card on a `task` message, and the poll on a `poll` message.
  final ChatTaskBrief? task;
  final ChatPoll? poll;

  /// What a local draft still has to send; null once on the server.
  final ChatOutgoing? outgoing;

  /// Not yet stored on the server.
  bool get local =>
      delivery == ChatDelivery.sending || delivery == ChatDelivery.failed;

  ChatMessage withDelivery(ChatDelivery value) => _copy(delivery: value);
  ChatMessage withPoll(ChatPoll value) => _copy(poll: value);

  /// A short preview of this message for a quote.
  ChatQuote get asQuote => (
    id: id,
    sender: sender,
    preview: body.isNotEmpty
        ? body
        : attachments.firstOrNull?.name ?? task?.title ?? poll?.question ?? '',
  );

  ChatMessage _copy({ChatDelivery? delivery, ChatPoll? poll}) => ChatMessage(
    id: id,
    body: body,
    sender: sender,
    mine: mine,
    at: at,
    system: system,
    hearts: hearts,
    hearted: hearted,
    delivery: delivery ?? this.delivery,
    seenBy: seenBy,
    attachments: attachments,
    task: task,
    poll: poll ?? this.poll,
    outgoing: outgoing,
    reactions: reactions,
    pinned: pinned,
    edited: edited,
    quote: quote,
    thread: thread,
  );
}

/// Everything the Chat inbox shows.
class ChatDirectory {
  /// Unread messages across the rows; a mention without a count is one.
  int get unread => [?pinned, ...tasks, ...recent, ...groups].fold(
    0,
    (sum, row) => sum + (row.badge == '@' ? 1 : int.tryParse(row.badge) ?? 0),
  );

  ChatDirectory(this.workspace, this.kind, Json? data)
    : name = data?['name'] ?? '',
      filters = List<String>.from(data?['filters'] ?? const []),
      section = data?['section'] ?? '',
      pinned = data == null ? null : ChatRow.fromJson(data['pinned']),
      tasks = [
        if (data?['task'] case [
          final String title,
          final String preview,
          final String time,
        ])
          ChatRow(
            initials: '',
            color: 'a3',
            name: title,
            preview: preview,
            time: time,
            badge: '@',
          ),
      ],
      recent = _rows(data?['recent']),
      groups = _rows(data?['groups']),
      people = _people(data?['people']),
      online = _people(data?['online']),
      request = switch (data?['request']) {
        [
          final String initials,
          final String color,
          final String name,
          final String role,
          final String detail,
          final String note,
          final String accepted,
        ] =>
          ChatRequest(
            row: ChatRow(initials: initials, color: color, name: name),
            role: role,
            detail: detail,
            note: note,
            accepted: accepted,
          ),
        _ => null,
      },
      example = data == null ? null : ChatExample(data['thread']);

  /// A server inbox.
  ChatDirectory.live({
    required this.workspace,
    required this.name,
    required this.pinned,
    required this.tasks,
    required this.recent,
    required this.groups,
    required this.request,
  }) : kind = WorkspaceKind.business,
       filters = const [
         'chat.labels.all',
         'chat.labels.unread',
         'chat.labels.mentions',
       ],
       section = 'chat.labels.task_conversations',
       people = const [],
       online = const [],
       example = null;

  final String workspace, name, section;
  final WorkspaceKind kind;
  final ChatRow? pinned;
  final List<String> filters;
  final List<ChatRow> tasks, groups, recent;
  final List<ChatContact> people, online;
  final ChatRequest? request;
  final ChatExample? example;
  static List<ChatRow> _rows(List? rows) => [
    for (final row in rows ?? []) ChatRow.fromJson(row),
  ];
  static List<ChatContact> _people(List? rows) => [
    for (final row in rows ?? []) ChatContact.fromList(row),
  ];
}

/// The prototype's sample thread.
class ChatExample {
  ChatExample(Json json)
    : peer = ChatContact.fromList(json['peer']),
      intro = json['intro'],
      mine = json['mine'],
      reply = json['reply'],
      voice = json['voice'],
      card = List<String>.from(json['card']);
  final ChatContact peer;
  final String intro, mine, reply, voice;
  final List<String> card;
}
