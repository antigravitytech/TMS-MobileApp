part of 'chat_repository.dart';

/// HTTP chat reads and writes, including polling fallback for realtime.
class LiveChatRepository
    with _LiveChatComposer, _LiveChatActions, _LiveChatGroups
    implements ChatRepository {
  const LiveChatRepository(this._network, {this.workspace, this.me});

  @override
  final NetworkCallsRepository _network;
  final AccountWorkspace? workspace;

  /// The signed-in user, whose messages are drawn on the right.
  final String? me;

  static const heart = '❤️';

  @override
  Duration? get inboxPolling => const Duration(seconds: 15);
  @override
  Duration? get threadPolling => const Duration(seconds: 5);

  @override
  String get _workspaceId {
    final id = workspace?.id;
    if (id == null) {
      throw const AccountFailure(NetworkFailureType.forbidden);
    }
    return Uri.encodeComponent(id);
  }

  @override
  Future<int> unreadCount() async {
    final body = accountPayload(
      await _network.get<Json>('/chat/get-unread-summary/$_workspaceId/'),
    );
    return _parse(() => body['total_unread'] as int? ?? 0);
  }

  @override
  Future<ChatDirectory> inbox() async {
    final id = _workspaceId;
    final [conversations, requests] = await Future.wait([
      _network.get<Json>(
        '/chat/list-conversations/$id/',
        queryParameters: {'page_size': 100},
      ),
      _network.get<Json>(
        '/chat/list-chat-requests/',
        queryParameters: {'page_size': 1},
      ),
    ]);
    requireAuthorizedResponses([conversations, requests]);
    final items = _items(accountPayload(conversations));
    final pending = _items(accountPayload(requests));
    return _parse(() {
      final rows = [for (final item in items) (item, _row(item))];
      final pinned = rows.where((r) => r.$1['is_pinned'] == true).firstOrNull;
      bool unpinned(Json item, Set<String> kinds) =>
          !identical(item, pinned?.$1) && kinds.contains(item['kind']);
      return ChatDirectory.live(
        workspace: workspace!.id,
        name: workspace!.name,
        pinned: pinned?.$2,
        tasks: [
          for (final (item, row) in rows)
            if (unpinned(item, {'task'})) row,
        ],
        recent: [
          for (final (item, row) in rows)
            if (unpinned(item, {'dm', 'group'})) row,
        ],
        groups: [
          for (final (item, row) in rows)
            if (unpinned(item, {'channel'})) row,
        ],
        request: switch (pending.firstOrNull) {
          final Json item => _request(item),
          null => null,
        },
      );
    });
  }

  @override
  Future<List<ChatContact>> searchPeople(
    ChatDirectory inbox,
    String query,
  ) async {
    final q = query.trim();
    if (q.length < 2) return const [];
    final body = accountPayload(
      await _network.get<Json>(
        '/chat/search-people/$_workspaceId/',
        queryParameters: {'q': q, 'page_size': 20},
      ),
    );
    return _parse(
      () => [
        for (final person in _items(body))
          ChatContact(
            _initials(_name(person)),
            _color(person['id'] as String),
            _name(person),
            person['job_title'] as String? ?? '',
            person['presence'] != null && person['presence'] != 'offline',
            id: person['id'] as String,
            photo: person['photo'] as String?,
          ),
      ],
    );
  }

  @override
  Future<ChatRow> start(
    ChatDirectory inbox,
    List<ChatContact> people, {
    required bool group,
    String title = '',
  }) async {
    if (!group) return startDirect(people.single);
    final id = _workspaceId;
    final detail = accountPayload(
      await _network.post<Json>(
        '/chat/create-conversation/$id/',
        data: {
          'kind': 'group',
          if (title.trim().isNotEmpty) 'title': title.trim(),
          'member_ids': [for (final p in people) p.id],
        },
      ),
    );
    return _parse(() => _row(detail));
  }

  @override
  Future<ChatRow> startTask(String taskId) async {
    final detail = accountPayload(
      await _network.post<Json>(
        '/chat/start-task-conversation/${Uri.encodeComponent(taskId)}/',
      ),
    );
    return _parse(() => _row(detail));
  }

  @override
  Future<ChatRow> startDirect(ChatContact person) async {
    final detail = accountPayload(
      await _network.post<Json>(
        '/chat/start-dm/$_workspaceId/',
        data: {'user_id': person.id},
      ),
    );
    return _parse(() => _row(detail));
  }

  @override
  Future<void> respond(ChatRequest request, {required bool accept}) async {
    final action = accept ? 'accept' : 'decline';
    accountPayload(
      await _network.post<Json>(
        '/chat/$action-chat-request/${Uri.encodeComponent(request.id)}/',
      ),
    );
  }

  @override
  Future<List<ChatMessage>> messages(String conversationId) async {
    final body = accountPayload(
      await _network.get<Json>(
        '/chat/list-messages/${Uri.encodeComponent(conversationId)}/',
        queryParameters: {'order': 'desc', 'page': 1, 'page_size': 50},
      ),
    );
    return _parse(
      () => [
        for (final m in _items(body)) _message(m),
      ].reversed.toList(growable: false),
    );
  }

  @override
  Future<void> markRead(String conversationId, String messageId) async {
    accountPayload(
      await _network.post<Json>(
        '/chat/mark-read/${Uri.encodeComponent(conversationId)}/',
        data: {'message_id': messageId},
      ),
    );
  }

  @override
  Future<ChatMessage> toggleHeart(ChatMessage message) async {
    final body = accountPayload(
      await _network.post<Json>(
        '/chat/toggle-reaction/${Uri.encodeComponent(message.id)}/',
        data: {'emoji': heart},
      ),
    );
    return _parse(() => _message(body));
  }

  // ----- Mapping -----

  static List<Json> _items(Json page) =>
      (page['items'] as List).cast<Json>().toList(growable: false);

  static String _name(Json? person) => [
    person?['first_name'],
    person?['last_name'],
  ].whereType<String>().join(' ').trim();

  static String _initials(String name) => name
      .split(' ')
      .where((w) => w.isNotEmpty)
      .take(2)
      .map((w) => w[0].toUpperCase())
      .join();

  /// One of the prototype's avatar tints, stable for an id.
  static String _color(String id) =>
      'a${id.codeUnits.fold(0, (a, b) => a + b) % 8 + 1}';

  @override
  ChatRow _row(Json item) {
    final kind = item['kind'] as String;
    final peer = item['peer'] as Json?;
    final group = item['group'] as Json?;
    final task = item['task'] as Json?;
    final title = item['title'] as String? ?? '';
    final name = switch (kind) {
      'dm' => _name(peer),
      'channel' when group != null => '${group['name']} › $title',
      'task' when task?['reference'] is String =>
        '${task!['reference']} · $title',
      _ =>
        title.isNotEmpty
            ? title
            : [
                for (final p in (item['member_preview'] as List? ?? const []))
                  _name(p as Json).split(' ').first,
              ].join(', '),
    };
    final last = item['last_message'] as Json?;
    final mentions = item['mention_count'] as int? ?? 0;
    final unread = item['unread_count'] as int? ?? 0;
    return ChatRow(
      id: item['id'] as String,
      kind: kind,
      online: peer?['presence'] != null && peer?['presence'] != 'offline',
      initials: kind == 'channel'
          ? (group?['glyph'] as String? ?? _initials(name))
          : _initials(name),
      color: kind == 'channel' && group?['color'] is String
          ? group!['color'] as String
          : _color(peer?['id'] as String? ?? item['id'] as String),
      name: name,
      preview: last?['preview'] as String? ?? '',
      badge: mentions > 0 ? '@' : (unread > 0 ? '$unread' : ''),
      at: DateTime.tryParse(
        last?['created_at'] as String? ?? item['updated_at'] as String? ?? '',
      )?.toLocal(),
      pinned: item['is_pinned'] == true,
      peerId: peer?['id'] as String? ?? '',
      lastMessageId: last?['id'] as String? ?? '',
      external: item['is_external'] == true,
      blockedByMe: item['blocked_by_me'] == true,
      photo: kind == 'dm' ? (peer?['photo'] as String?) : null,
      notify: item['is_muted'] == true
          ? ChatNotify.muted
          : item['mentions_only'] == true
          ? ChatNotify.mentions
          : ChatNotify.all,
    );
  }

  ChatRequest _request(Json item) {
    final conversation = item['conversation'] as Json;
    final requester = item['requester'] as Json;
    final name = _name(requester);
    return ChatRequest(
      id: conversation['id'] as String,
      row: ChatRow(
        id: conversation['id'] as String,
        initials: _initials(name),
        color: _color(requester['id'] as String),
        name: name,
        photo: requester['photo'] as String?,
      ),
      role: 'chat.labels.external',
      detail: requester['job_title'] as String? ?? requester['email'] as String,
    );
  }

  @override
  ChatMessage _message(Json m) {
    final sender = m['sender'] as Json?;
    final type = m['type'] as String;
    final hearts = (m['reactions'] as List? ?? const [])
        .cast<Json>()
        .where((r) => r['emoji'] == heart)
        .firstOrNull;
    final body = m['body'] as String?;
    return ChatMessage(
      id: m['id'] as String,
      body: switch (type) {
        'task' || 'poll' => body ?? '',
        'birthday' => body?.isNotEmpty == true ? body! : '🎂',
        'system' =>
          body ?? (m['system_event'] as String? ?? '').replaceAll('_', ' '),
        _ => body ?? '',
      },
      sender: _name(sender),
      mine: sender != null && sender['id'] == me,
      system: type == 'system',
      at: DateTime.parse(m['created_at'] as String).toLocal(),
      hearts: hearts?['count'] as int? ?? 0,
      hearted: hearts?['reacted_by_me'] as bool? ?? false,
      reactions: [
        for (final r in (m['reactions'] as List? ?? const []).cast<Json>())
          (
            emoji: r['emoji'] as String? ?? '',
            count: r['count'] as int? ?? 0,
            mine: r['reacted_by_me'] as bool? ?? false,
          ),
      ],
      pinned: m['is_pinned'] == true,
      edited: m['edited_at'] != null,
      quote: _LiveChatComposer._quote(m['reply_to']),
      thread: _LiveChatComposer._thread(m['thread']),
      attachments: _LiveChatComposer._attachments(m['attachments']),
      task: type == 'task' ? _LiveChatComposer._taskBrief(m['task']) : null,
      poll: type == 'poll' ? _LiveChatComposer._poll(m['poll']) : null,
      seenBy: m['seen_by_count'] as int? ?? 0,
      delivery: (m['seen_by_count'] as int? ?? 0) > 0
          ? ChatDelivery.seen
          : ChatDelivery.delivered,
    );
  }

  static T _parse<T>(T Function() read) {
    try {
      return read();
    } on TypeError {
      throw const AccountFailure(NetworkFailureType.invalidResponse);
    } on FormatException {
      throw const AccountFailure(NetworkFailureType.invalidResponse);
    }
  }
}
