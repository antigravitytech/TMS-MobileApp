part of 'chat_repository.dart';

/// Chat groups and their channels and members, plus a conversation's
/// linked tasks.
mixin _LiveChatGroups {
  NetworkCallsRepository get _network;
  String get _workspaceId;
  ChatRow _row(Json item);

  bool get groupsSupported => true;

  static String _id(String id) => Uri.encodeComponent(id);

  ChatGroup _group(Json g) {
    final name = g['name'] as String? ?? '';
    final color = g['color'] as String? ?? chatGroupColor(name);
    final glyph = g['glyph'] as String? ?? chatGroupGlyph(name);
    return ChatGroup(
      id: g['id'] as String,
      name: name,
      description: g['description'] as String? ?? '',
      color: color,
      glyph: glyph,
      private: g['privacy'] == 'private',
      allowMemberChannels: g['allow_member_channels'] != false,
      role: switch (g['my_role']) {
        'owner' => ChatGroupRole.owner,
        'member' => ChatGroupRole.member,
        _ => null,
      },
      member: g['is_member'] == true,
      memberCount: g['member_count'] as int? ?? 0,
      channelCount: g['channel_count'] as int? ?? 0,
      unread: g['unread_count'] as int? ?? 0,
      channels: [
        for (final c in (g['channels'] as List? ?? const []).cast<Json>())
          _row({
            'kind': 'channel',
            'group': {'name': name, 'glyph': glyph, 'color': color},
            ...c,
          }),
      ],
      members: [
        for (final m in (g['members'] as List? ?? const []).cast<Json>())
          (
            membershipId: '${m['id']}',
            userId: '${(m['user'] as Json?)?['id'] ?? m['user_id'] ?? m['id']}',
            name: LiveChatRepository._name(m['user'] as Json? ?? m),
            role: m['role'] == 'owner'
                ? ChatGroupRole.owner
                : ChatGroupRole.member,
            photo: (m['user'] as Json? ?? m)['photo'] as String?,
          ),
      ],
    );
  }

  Future<ChatGroup> _read(Future<ApiResponse<Json>> call) async {
    final body = accountPayload(await call);
    return LiveChatRepository._parse(() => _group(body));
  }

  Future<List<ChatGroup>> groups() async {
    final page = accountPayload(
      await _network.get<Json>(
        '/chat/list-groups/$_workspaceId/',
        queryParameters: {'page_size': 100},
      ),
    );
    return LiveChatRepository._parse(
      () => [for (final g in LiveChatRepository._items(page)) _group(g)],
    );
  }

  Future<ChatGroup> group(String id) =>
      _read(_network.get<Json>('/chat/get-group/${_id(id)}/'));

  Future<ChatGroup> createGroup(ChatGroupDraft d) => _read(
    _network.post<Json>(
      '/chat/create-group/$_workspaceId/',
      data: {
        'name': d.name,
        'description': d.description,
        'color': chatGroupColor(d.name),
        'glyph': chatGroupGlyph(d.name),
        'privacy': d.private ? 'private' : 'public',
        'allow_member_channels': d.allowMemberChannels,
        'members': [
          for (final id in d.memberIds) {'user_id': id, 'role': 'member'},
        ],
      },
    ),
  );

  Future<ChatGroup> updateGroup(String id, ChatGroupDraft d) => _read(
    _network.put<Json>(
      '/chat/update-group/${_id(id)}/',
      data: {
        'name': d.name,
        'description': d.description,
        'privacy': d.private ? 'private' : 'public',
        'allow_member_channels': d.allowMemberChannels,
      },
    ),
  );

  Future<void> deleteGroup(String id) async => accountPayload(
    await _network.delete<Object>('/chat/delete-group/${_id(id)}/'),
  );

  Future<ChatGroup> joinGroup(String id) =>
      _read(_network.post<Json>('/chat/join-group/${_id(id)}/'));

  Future<void> leaveGroup(String id) async => accountPayload(
    await _network.post<Object>('/chat/leave-group/${_id(id)}/'),
  );

  Future<ChatGroup> addGroupMembers(String id, List<String> userIds) => _read(
    _network.post<Json>(
      '/chat/add-group-member/${_id(id)}/',
      data: {'user_ids': userIds, 'role': 'member'},
    ),
  );

  Future<void> setGroupMemberRole(
    String id,
    String membershipId,
    ChatGroupRole role,
  ) async => accountPayload(
    await _network.patch<Object>(
      '/chat/set-group-member-role/${_id(id)}/${_id(membershipId)}/',
      data: {'role': role.name},
    ),
  );

  Future<void> removeGroupMember(String id, String membershipId) async =>
      accountPayload(
        await _network.delete<Object>(
          '/chat/remove-group-member/${_id(id)}/${_id(membershipId)}/',
        ),
      );

  Future<ChatRow> createChannel(String groupId, ChatChannelDraft d) async {
    final body = accountPayload(
      await _network.post<Json>(
        '/chat/create-channel/${_id(groupId)}/',
        data: {
          'name': d.name,
          'description': d.description,
          'is_private': d.private,
          if (d.private) 'member_ids': d.memberIds,
        },
      ),
    );
    return LiveChatRepository._parse(() => _row({'kind': 'channel', ...body}));
  }

  /// Tasks the conversation's cards or `#TK-…` text point at.
  Future<List<ChatTaskBrief>> linkedTasks(String conversationId) async {
    final page = accountPayload(
      await _network.get<Json>(
        '/chat/list-linked-tasks/${_id(conversationId)}/',
        queryParameters: {'page_size': 50},
      ),
    );
    return LiveChatRepository._parse(
      () => [
        for (final t in LiveChatRepository._items(page))
          ?_LiveChatComposer._taskBrief(t),
      ],
    );
  }
}
