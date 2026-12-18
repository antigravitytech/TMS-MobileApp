part of 'chat_repository.dart';

/// [ChatManageRepository] over the `/chat` API.
class LiveChatManage implements ChatManageRepository {
  const LiveChatManage(this._chat);

  final LiveChatRepository _chat;

  NetworkCallsRepository get _network => _chat._network;
  String get _ws => _chat._workspaceId;
  static String _e(String id) => Uri.encodeComponent(id);

  Future<T> _send<T>(Future<ApiResponse<T>> request) async =>
      accountPayload(await request);

  @override
  Future<ChatConversationInfo> info(String conversationId) async {
    final body = await _send(
      _network.get<Json>('/chat/get-conversation/${_e(conversationId)}/'),
    );
    return LiveChatRepository._parse(
      () => ChatConversationInfo(
        row: _chat._row(body),
        canManage: body['can_manage'] == true,
        me: _chat.me ?? '',
        members: [
          for (final m in (body['members'] as List? ?? const []).cast<Json>())
            if (m['user'] case final Json user)
              ChatMember(
                user['id'] as String,
                LiveChatRepository._name(user),
                user['job_title'] as String? ?? '',
                photo: user['photo'] as String?,
              ),
        ],
      ),
    );
  }

  @override
  Future<void> markUnread(ChatRow row) => _send(
    _network.post<Object>(
      '/chat/mark-unread/${_e(row.id)}/',
      data: {'message_id': row.lastMessageId},
    ),
  );

  @override
  Future<void> hide(String conversationId) => _send(
    _network.put<Object>(
      '/chat/update-conversation-state/${_e(conversationId)}/',
      data: {'is_hidden': true},
    ),
  );

  @override
  Future<void> delete(String conversationId) => _send(
    _network.delete<Object>('/chat/delete-conversation/${_e(conversationId)}/'),
  );

  @override
  Future<void> addMembers(String conversationId, List<String> userIds) => _send(
    _network.post<Object>(
      '/chat/add-conversation-member/${_e(conversationId)}/',
      data: {'user_ids': userIds},
    ),
  );

  @override
  Future<void> removeMember(String conversationId, String userId) => _send(
    _network.delete<Object>(
      '/chat/remove-conversation-member/${_e(conversationId)}/${_e(userId)}/',
    ),
  );

  @override
  Future<void> report(
    String conversationId,
    ChatReportReason reason, {
    String note = '',
  }) => _send(
    _network.post<Object>(
      '/chat/report/${_e(conversationId)}/',
      data: {
        'reason': reason.name,
        'message_id': null,
        'note': note.trim().isEmpty ? null : note.trim(),
      },
    ),
  );

  @override
  Future<void> block(String userId) => _send(
    _network.post<Object>('/chat/block-user/$_ws/', data: {'user_id': userId}),
  );

  @override
  Future<void> unblock(String userId) =>
      _send(_network.delete<Object>('/chat/unblock-user/$_ws/${_e(userId)}/'));

  @override
  Future<List<ChatMember>> blocked() async {
    final body = await _send(_network.get<Object>('/chat/list-blocked/$_ws/'));
    return LiveChatRepository._parse(
      () => [
        for (final p
            in (body is List ? body : (body as Json)['items'] as List)
                .cast<Json>())
          ChatMember(
            p['id'] as String,
            LiveChatRepository._name(p),
            p['job_title'] as String? ?? '',
            photo: p['photo'] as String?,
          ),
      ],
    );
  }

  @override
  Future<List<ChatSearchHit>> search(String query) async {
    final page = await _send(
      _network.get<Json>(
        '/chat/search-messages/$_ws/',
        queryParameters: {'q': query.trim(), 'page_size': 20},
      ),
    );
    return LiveChatRepository._parse(
      () => [
        for (final hit in LiveChatRepository._items(page))
          _hit(hit['message'] as Json, hit['conversation'] as Json),
      ],
    );
  }

  static ChatSearchHit _hit(Json message, Json conversation) {
    final peer = conversation['peer'];
    final title = conversation['title'] as String? ?? '';
    final group = conversation['group_name'] as String?;
    final reference = conversation['task_reference'] as String?;
    return ChatSearchHit(
      conversationId: conversation['id'] as String,
      place: switch (conversation['kind']) {
        'dm' when peer is Json => LiveChatRepository._name(peer),
        'channel' when group != null => '$group › $title',
        'task' when reference != null => '$reference · $title',
        _ => title,
      },
      body: message['body'] as String? ?? message['preview'] as String? ?? '',
      sender: message['sender'] is Json
          ? LiveChatRepository._name(message['sender'] as Json)
          : '',
      at: DateTime.tryParse(message['created_at'] as String? ?? '')?.toLocal(),
    );
  }

  @override
  Future<List<ChatRow>> external() async {
    final page = await _send(
      _network.get<Json>(
        '/chat/list-external-conversations/',
        queryParameters: {'page_size': 100},
      ),
    );
    return LiveChatRepository._parse(
      () => [for (final c in LiveChatRepository._items(page)) _chat._row(c)],
    );
  }
}
