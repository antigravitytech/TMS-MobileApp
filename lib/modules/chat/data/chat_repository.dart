import 'dart:convert';

import 'package:dio/dio.dart' show FormData, MultipartFile;
import 'package:intl/intl.dart' show DateFormat;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/environment.dart';
import '../../../core/network/api_response.dart';
import '../../../core/network/network_calls_repository.dart';
import '../../authentication/application/account_session.dart';
import '../../authentication/domain/account.dart';
import '../../home/application/live_home.dart';
import '../../workspace/application/local_workspaces.dart';
import '../../workspace/domain/local_workspace.dart';
import '../../workspace/domain/workspace_kind.dart';
import '../domain/chat_manage.dart';
import '../domain/chat_models.dart';

part 'live_chat_repository.dart';
part 'live_chat_actions.dart';
part 'live_chat_composer.dart';
part 'chat_manage_repository.dart';
part 'live_chat_groups.dart';
part 'live_chat_manage.dart';
part 'mock_chat_manage.dart';
part 'mock_chat_repository.dart';

final _chatFixtures = FutureProvider<Json>(
  (ref) async =>
      jsonDecode(
            // The provider keeps the result; skipping the bundle's cache
            // avoids sharing one pending load between app instances.
            await rootBundle.loadString(
              'assets/fixtures/workspace_chats.json',
              cache: false,
            ),
          )
          as Json,
);

final chatRepositoryProvider = Provider<ChatRepository>((ref) {
  if (!ref.watch(environmentProvider).isLive) {
    final fixtures = ref.watch(_chatFixtures.future);
    final directory = ref.watch(localWorkspacesProvider.future);
    return MockChatRepository(
      fixtures: () => fixtures,
      workspace: () async => (await directory).active,
    );
  }
  return LiveChatRepository(
    ref.watch(networkCallsRepositoryProvider),
    workspace: ref.watch(activeLiveWorkspaceProvider),
    me: ref.watch(accountSessionProvider.select((account) => account?.id)),
  );
});

abstract class ChatRepository {
  /// How often an open inbox or conversation should refresh; null when the
  /// data only changes locally.
  Duration? get inboxPolling;
  Duration? get threadPolling;

  Future<ChatDirectory> inbox();

  /// Unread messages across my conversations, for the Chat tab badge.
  Future<int> unreadCount();

  /// People who can be messaged, matching [query].
  Future<List<ChatContact>> searchPeople(ChatDirectory inbox, String query);

  /// Opens a direct message with one person, or a group chat with several.
  Future<ChatRow> start(
    ChatDirectory inbox,
    List<ChatContact> people, {
    required bool group,
    String title = '',
  });

  Future<ChatRow> startDirect(ChatContact person);

  /// Opens, or creates on first use, the conversation for a task.
  Future<ChatRow> startTask(String taskId);

  Future<void> respond(ChatRequest request, {required bool accept});

  Future<ChatRow> conversation(String id, {required String workspaceId});

  /// A server conversation's latest messages, oldest first.
  Future<List<ChatMessage>> messages(String conversationId);
  Future<ChatMessage> send(String conversationId, ChatOutgoing message);
  Future<void> markRead(String conversationId, String messageId);
  Future<ChatMessage> toggleHeart(ChatMessage message);

  /// Adds my [emoji] reaction, or takes it back.
  Future<ChatMessage> react(ChatMessage message, String emoji);
  Future<ChatMessage> pin(ChatMessage message, {required bool pinned});
  Future<ChatMessage> edit(ChatMessage message, String body);
  Future<void> delete(ChatMessage message);

  /// A conversation's pinned messages, and the files shared in it.
  Future<List<ChatMessage>> pinnedMessages(String conversationId);
  Future<List<(ChatAttachment, String)>> files(String conversationId);
  Future<void> setNotify(String conversationId, ChatNotify notify);

  /// Pins the conversation to the top of my inbox, or unpins it.
  Future<void> pinConversation(String conversationId, {required bool pinned});

  /// Tasks the conversation's task cards or `#TK-…` text point at.
  Future<List<ChatTaskBrief>> linkedTasks(String conversationId);

  /// Chat groups, which hold channels. Mock mode has none; its Groups tab
  /// keeps the prototype's channel rows.
  bool get groupsSupported;
  Future<List<ChatGroup>> groups();

  /// One group with its channels and members.
  Future<ChatGroup> group(String id);
  Future<ChatGroup> createGroup(ChatGroupDraft draft);
  Future<ChatGroup> updateGroup(String id, ChatGroupDraft draft);
  Future<void> deleteGroup(String id);
  Future<ChatGroup> joinGroup(String id);
  Future<void> leaveGroup(String id);
  Future<ChatGroup> addGroupMembers(String id, List<String> userIds);
  Future<void> setGroupMemberRole(
    String id,
    String membershipId,
    ChatGroupRole role,
  );
  Future<void> removeGroupMember(String id, String membershipId);
  Future<ChatRow> createChannel(String groupId, ChatChannelDraft draft);

  /// A thread's replies, oldest first. Send one with
  /// [ChatOutgoing.threadRootId].
  Future<List<ChatMessage>> threadReplies(String rootId);

  /// Workspace members matching [query], for `@` mentions.
  Future<List<ChatMember>> members(String query);

  /// Tasks matching [query], for `#` references.
  Future<List<ChatTaskBrief>> tasks(String query);

  /// Assignees and projects for a task created from chat.
  Future<ChatTaskOptions> taskOptions();

  /// Who will review a task for [assigneeId], or null when nobody will.
  Future<String?> approver(String assigneeId, {String? projectId});

  /// Creates the task and returns its card message.
  Future<ChatMessage> createTask(String conversationId, ChatTaskDraft draft);

  /// Posts a poll; it arrives in the feed as a `poll` message.
  Future<void> createPoll(String conversationId, ChatPollDraft draft);

  /// Replaces my votes on [poll].
  Future<ChatPoll> vote(ChatPoll poll, Set<String> optionIds);
}
