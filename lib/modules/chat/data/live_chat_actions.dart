part of 'chat_repository.dart';

/// Message actions and conversation details: reactions, pins, edits,
/// deletes, pinned messages, shared files and notifications.
mixin _LiveChatActions {
  NetworkCallsRepository get _network;
  ChatMessage _message(Json m);

  Future<ChatMessage> react(ChatMessage message, String emoji) async {
    final body = accountPayload(
      await _network.post<Json>(
        '/chat/toggle-reaction/${Uri.encodeComponent(message.id)}/',
        data: {'emoji': emoji},
      ),
    );
    return LiveChatRepository._parse(() => _message(body));
  }

  Future<ChatMessage> pin(ChatMessage message, {required bool pinned}) async {
    final body = accountPayload(
      await _network.patch<Json>(
        '/chat/pin-message/${Uri.encodeComponent(message.id)}/',
        data: {'pinned': pinned},
      ),
    );
    return LiveChatRepository._parse(() => _message(body));
  }

  Future<ChatMessage> edit(ChatMessage message, String body) async {
    final json = accountPayload(
      await _network.patch<Json>(
        '/chat/edit-message/${Uri.encodeComponent(message.id)}/',
        data: {'body': body},
      ),
    );
    return LiveChatRepository._parse(() => _message(json));
  }

  Future<void> delete(ChatMessage message) async {
    accountPayload(
      await _network.delete<Object>(
        '/chat/delete-message/${Uri.encodeComponent(message.id)}/',
      ),
    );
  }

  Future<List<ChatMessage>> pinnedMessages(String conversationId) async {
    final page = accountPayload(
      await _network.get<Json>(
        '/chat/list-pinned-messages/${Uri.encodeComponent(conversationId)}/',
        queryParameters: {'page_size': 50},
      ),
    );
    return LiveChatRepository._parse(
      () => [for (final m in LiveChatRepository._items(page)) _message(m)],
    );
  }

  Future<List<(ChatAttachment, String)>> files(String conversationId) async {
    final page = accountPayload(
      await _network.get<Json>(
        '/chat/list-conversation-files/${Uri.encodeComponent(conversationId)}/',
        queryParameters: {'page_size': 50},
      ),
    );
    return LiveChatRepository._parse(
      () => [
        for (final f in LiveChatRepository._items(page))
          (
            _LiveChatComposer._attachments([f]).single,
            LiveChatRepository._name(f['sender'] as Json?),
          ),
      ],
    );
  }

  Future<void> setNotify(String conversationId, ChatNotify notify) async {
    accountPayload(
      await _network.put<Object>(
        '/chat/update-conversation-state/${Uri.encodeComponent(conversationId)}/',
        data: {
          'is_muted': notify == ChatNotify.muted,
          'mentions_only': notify == ChatNotify.mentions,
        },
      ),
    );
  }
}
