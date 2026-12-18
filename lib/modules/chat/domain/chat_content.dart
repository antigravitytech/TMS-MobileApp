import '../../files/domain/file_item.dart' show PickedFile;

export '../../files/domain/file_item.dart' show PickedFile;

/// A file on a message. [kind] is `image`, `video`, `audio`, `pdf` or
/// `document`.
class ChatAttachment {
  const ChatAttachment({
    required this.name,
    required this.kind,
    this.url,
    this.size = 0,
    this.downloadUrl,
    this.path,
  });
  final String name, kind;

  /// The signed link for previews, and the one that saves with the file's
  /// name.
  final String? url, downloadUrl;
  final int size;

  /// The file on this device, while a message I sent is still uploading.
  final String? path;

  /// Images and videos show as pictures, not file rows.
  bool get media =>
      (kind == 'image' || kind == 'video') && (url != null || path != null);
}

/// The task card on a `task` message, or a `#` suggestion.
class ChatTaskBrief {
  const ChatTaskBrief({
    required this.id,
    required this.reference,
    required this.title,
    required this.status,
  });
  final String id, reference, title, status;
}

class ChatPollOption {
  const ChatPollOption(this.id, this.label, this.votes);
  final String id, label;
  final int votes;
}

/// A poll posted in the conversation; votes here and in Polls are the same.
class ChatPoll {
  const ChatPoll({
    required this.id,
    required this.question,
    required this.options,
    required this.multiple,
    required this.closed,
    required this.myVotes,
  });
  final String id, question;
  final List<ChatPollOption> options;
  final bool multiple, closed;
  final Set<String> myVotes;

  int get totalVotes => options.fold(0, (sum, o) => sum + o.votes);
}

/// Someone who can be mentioned or assigned.
class ChatMember {
  const ChatMember(this.id, this.name, this.title, {this.photo});
  final String id, name, title;

  /// Their profile photo, when they have one.
  final String? photo;
}

/// What I send: text plus files and the people I mentioned.
class ChatOutgoing {
  const ChatOutgoing(
    this.text, {
    this.attachments = const [],
    this.mentions = const [],
    this.replyTo,
    this.threadRootId,
    this.alsoToChannel = false,
  });
  final String text;
  final List<PickedFile> attachments;

  /// User ids.
  final List<String> mentions;

  /// The message being quoted, and the thread this reply belongs to.
  final ChatQuote? replyTo;
  final String? threadRootId;

  /// With [threadRootId] in a channel: also post a copy in the channel.
  final bool alsoToChannel;
}

/// A quoted message: its id, who wrote it and a short preview.
typedef ChatQuote = ({String id, String sender, String preview});

/// A thread root's replies: how many, and the latest one.
typedef ChatThreadSummary = ({int replies, DateTime? lastAt, String last});

/// The "Create a task from chat" form.
typedef ChatTaskDraft = ({
  String title,
  String description,
  String assigneeId,
  DateTime dueDate,
  String priority,
  String? projectId,
});

/// The "New poll" form.
typedef ChatPollDraft = ({
  String question,
  List<String> options,
  bool multiple,
  DateTime? closesOn,
});

/// Assignees and projects for a task created from chat.
class ChatTaskOptions {
  const ChatTaskOptions({required this.people, required this.projects});
  final List<ChatMember> people;

  /// `(id, name)` pairs.
  final List<(String, String)> projects;
}
