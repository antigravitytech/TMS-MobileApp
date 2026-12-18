part of 'chat_repository.dart';

/// The composer's calls: sending with files and mentions, `@`/`#`
/// suggestions, tasks created from chat, and polls.
mixin _LiveChatComposer {
  NetworkCallsRepository get _network;
  String get _workspaceId;
  ChatMessage _message(Json m);

  static final _day = DateFormat('yyyy-MM-dd');

  Future<ChatMessage> send(String conversationId, ChatOutgoing message) async {
    final form = FormData();
    if (message.text.trim().isNotEmpty) {
      form.fields.add(MapEntry('body', message.text.trim()));
    }
    for (final id in message.mentions) {
      form.fields.add(MapEntry('mentioned_user_ids', id));
    }
    if (message.replyTo case final quote?) {
      form.fields.add(MapEntry('reply_to_id', quote.id));
    }
    if (message.threadRootId case final root?) {
      form.fields.add(MapEntry('thread_root_id', root));
      if (message.alsoToChannel) {
        form.fields.add(const MapEntry('also_send_to_channel', 'true'));
      }
    }
    for (final file in message.attachments) {
      form.files.add(
        MapEntry(
          'attachments',
          await MultipartFile.fromFile(file.path, filename: file.name),
        ),
      );
    }
    final body = accountPayload(
      await _network.post<Json>(
        '/chat/send-message/${Uri.encodeComponent(conversationId)}/',
        data: form,
      ),
    );
    return LiveChatRepository._parse(() => _message(body['message'] as Json));
  }

  Future<List<ChatMember>> members(String query) async {
    final page = accountPayload(
      await _network.get<Json>(
        '/workspace/list-members/$_workspaceId/',
        queryParameters: {
          'status': 'active',
          'page_size': 20,
          if (query.isNotEmpty) 'search': query,
        },
      ),
    );
    return LiveChatRepository._parse(
      () => [
        for (final m in LiveChatRepository._items(page))
          if (m['user'] case final Json user) _member(user, m),
      ],
    );
  }

  Future<List<ChatTaskBrief>> tasks(String query) async {
    final page = accountPayload(
      await _network.get<Json>(
        '/task/list-tasks/$_workspaceId/',
        queryParameters: {
          'scope': 'all',
          'page_size': 20,
          if (query.isNotEmpty) 'search': query,
        },
      ),
    );
    return LiveChatRepository._parse(
      () => [for (final t in LiveChatRepository._items(page)) ?_taskBrief(t)],
    );
  }

  Future<ChatTaskOptions> taskOptions() async {
    final [people, projects] = await Future.wait([
      members(''),
      _network
          .get<Json>(
            '/project/list-projects/$_workspaceId/',
            queryParameters: {'page_size': 100},
          )
          .then(accountPayload),
    ]);
    return LiveChatRepository._parse(
      () => ChatTaskOptions(
        people: people as List<ChatMember>,
        projects: [
          for (final p in LiveChatRepository._items(projects as Json))
            (p['id'] as String, p['name'] as String),
        ],
      ),
    );
  }

  Future<String?> approver(String assigneeId, {String? projectId}) async {
    final body = accountPayload(
      await _network.get<Json>(
        '/task/resolve-approver/$_workspaceId/',
        queryParameters: {'assignee_id': assigneeId, 'project_id': ?projectId},
      ),
    );
    final name = LiveChatRepository._name(body['approver'] as Json?);
    return name.isEmpty ? null : name;
  }

  Future<ChatMessage> createTask(
    String conversationId,
    ChatTaskDraft draft,
  ) async {
    final body = accountPayload(
      await _network.post<Json>(
        '/chat/create-task/${Uri.encodeComponent(conversationId)}/',
        data: {
          'message_id': null,
          'title': draft.title.trim(),
          'description': draft.description.trim().isEmpty
              ? null
              : draft.description.trim(),
          'assignee_id': draft.assigneeId,
          'due_date': _day.format(draft.dueDate),
          'priority': draft.priority,
          'project_id': draft.projectId,
        },
      ),
    );
    return LiveChatRepository._parse(() => _message(body['message'] as Json));
  }

  Future<void> createPoll(String conversationId, ChatPollDraft draft) async {
    accountPayload(
      await _network.post<Json>(
        '/poll/create-poll/$_workspaceId/',
        data: {
          'question': draft.question.trim(),
          'options': [for (final o in draft.options) o.trim()],
          'multiple': draft.multiple,
          'conversation_id': conversationId,
          'closes_on': draft.closesOn == null
              ? null
              : _day.format(draft.closesOn!),
        },
      ),
    );
  }

  Future<ChatPoll> vote(ChatPoll poll, Set<String> optionIds) async {
    final body = accountPayload(
      await _network.post<Json>(
        '/poll/vote-poll/${Uri.encodeComponent(poll.id)}/',
        data: {'option_ids': optionIds.toList()},
      ),
    );
    return LiveChatRepository._parse(
      () => _poll(body) ?? (throw const FormatException()),
    );
  }

  static ChatMember _member(Json user, Json membership) => ChatMember(
    user['id'] as String,
    LiveChatRepository._name(user),
    membership['job_title'] as String? ?? user['job_title'] as String? ?? '',
    photo: user['photo'] as String?,
  );

  /// `reply_to`: `{ id, sender, preview }`, or null.
  static ChatQuote? _quote(Object? json) => switch (json) {
    {'id': final String id} => (
      id: id,
      sender: LiveChatRepository._name((json as Json)['sender'] as Json?),
      preview: json['preview'] as String? ?? '',
    ),
    _ => null,
  };

  /// `thread` on a root message; null until it has a reply.
  static ChatThreadSummary? _thread(Object? json) => switch (json) {
    {'reply_count': final int count} when count > 0 => (
      replies: count,
      lastAt: DateTime.tryParse(
        (json as Json)['last_reply_at'] as String? ?? '',
      )?.toLocal(),
      last: json['last_reply_preview'] as String? ?? '',
    ),
    _ => null,
  };

  static List<ChatAttachment> _attachments(Object? list) => [
    for (final a in (list as List? ?? const []).cast<Json>())
      ChatAttachment(
        name: a['file_name'] as String? ?? a['name'] as String? ?? '',
        kind: a['kind'] as String? ?? 'document',
        url: a['file_url'] as String?,
        downloadUrl: a['download_url'] as String?,
        size: a['file_size'] as int? ?? 0,
      ),
  ];

  static ChatTaskBrief? _taskBrief(Object? json) => switch (json) {
    {'id': final String id, 'reference': final String reference} =>
      ChatTaskBrief(
        id: id,
        reference: reference,
        title: (json as Json)['title'] as String? ?? '',
        status: json['status'] as String? ?? '',
      ),
    _ => null,
  };

  static ChatPoll? _poll(Object? json) {
    if (json is! Json) return null;
    return ChatPoll(
      id: json['id'] as String,
      question: json['question'] as String? ?? '',
      options: [
        for (final o in (json['options'] as List).cast<Json>())
          ChatPollOption(
            o['id'] as String,
            o['label'] as String,
            o['votes'] as int? ?? 0,
          ),
      ],
      multiple: json['multiple'] == true,
      closed: json['closed'] == true,
      myVotes: {...(json['my_votes'] as List? ?? const []).cast<String>()},
    );
  }
}
