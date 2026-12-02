import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../authentication/application/account_session.dart';
import '../data/chat_directory.dart';
import '../../tasks/application/tasks_controller.dart';
import '../../tasks/data/tasks_repository.dart';
import '../data/chat_repository.dart';

/// The chat groups I can see. Empty in mock mode.
final chatGroupsProvider =
    AsyncNotifierProvider.autoDispose<ChatGroups, List<ChatGroup>>(
      ChatGroups.new,
      retry: (_, _) => null,
    );

class ChatGroups extends AsyncNotifier<List<ChatGroup>> {
  @override
  Future<List<ChatGroup>> build() {
    final repository = ref.watch(chatRepositoryProvider);
    if (!repository.groupsSupported) return Future.value(const []);
    return guardSession(ref, repository.groups);
  }

  /// Creates a group with its General channel and returns it.
  Future<ChatGroup> create(ChatGroupDraft draft) async {
    final group = await guardSession(
      ref,
      () => ref.read(chatRepositoryProvider).createGroup(draft),
    );
    if (ref.mounted) {
      state = AsyncData([group, ...?state.value]);
      ref.invalidate(chatDirectoryProvider);
    }
    return group;
  }
}

/// The catalog key of what's wrong with a group form, or null. A new
/// group needs someone besides me.
String? chatGroupError(ChatGroupDraft draft, {required bool creating}) {
  if (draft.name.trim().isEmpty) return 'chat.groups.need_name';
  if (creating && draft.memberIds.isEmpty) return 'chat.groups.need_member';
  return null;
}

String? chatChannelError(ChatChannelDraft draft) {
  if (draft.name.trim().isEmpty) return 'chat.groups.need_name';
  if (draft.private && draft.memberIds.isEmpty) {
    return 'chat.groups.need_member';
  }
  return null;
}

/// One group with its channels and members.
final chatGroupProvider = AsyncNotifierProvider.autoDispose
    .family<ChatGroupController, ChatGroup, String>(
      ChatGroupController.new,
      retry: (_, _) => null,
    );

class ChatGroupController extends AsyncNotifier<ChatGroup> {
  ChatGroupController(this.id);
  final String id;

  ChatRepository get _repository => ref.read(chatRepositoryProvider);

  @override
  Future<ChatGroup> build() =>
      guardSession(ref, () => ref.watch(chatRepositoryProvider).group(id));

  /// Runs [change], reloads the group, and refreshes the lists that show it.
  Future<void> _change(Future<Object?> Function() change) async {
    await guardSession(ref, change);
    if (!ref.mounted) return;
    ref
      ..invalidate(chatGroupsProvider)
      ..invalidate(chatDirectoryProvider);
    state = AsyncData(await guardSession(ref, () => _repository.group(id)));
  }

  Future<void> join() => _change(() => _repository.joinGroup(id));

  /// Leaving or deleting ends with no group to show, so the sheet closes.
  Future<void> leave() async {
    await guardSession(ref, () => _repository.leaveGroup(id));
    ref
      ..invalidate(chatGroupsProvider)
      ..invalidate(chatDirectoryProvider);
  }

  Future<void> delete() async {
    await guardSession(ref, () => _repository.deleteGroup(id));
    ref
      ..invalidate(chatGroupsProvider)
      ..invalidate(chatDirectoryProvider);
  }

  Future<void> edit(ChatGroupDraft draft) =>
      _change(() => _repository.updateGroup(id, draft));

  Future<void> addMembers(List<String> userIds) =>
      _change(() => _repository.addGroupMembers(id, userIds));

  Future<void> setRole(ChatGroupMember m, ChatGroupRole role) =>
      _change(() => _repository.setGroupMemberRole(id, m.membershipId, role));

  Future<void> remove(ChatGroupMember m) =>
      _change(() => _repository.removeGroupMember(id, m.membershipId));

  /// Creates a channel and returns it, to open.
  Future<ChatRow> createChannel(ChatChannelDraft draft) async {
    final channel = await guardSession(
      ref,
      () => _repository.createChannel(id, draft),
    );
    await _change(() async => null);
    return channel;
  }
}

/// Tasks linked to a conversation, for its details sheet.
final chatLinkedTasksProvider = FutureProvider.autoDispose
    .family<List<ChatTaskBrief>, String>(
      (ref, id) => guardSession(
        ref,
        () => ref.watch(chatRepositoryProvider).linkedTasks(id),
      ),
      retry: (_, _) => null,
    );

/// Loads a linked task and makes it the open task, for the task screen.
final openChatTaskProvider = Provider<Future<void> Function(String taskId)>(
  (ref) => (taskId) async {
    final task = await guardSession(
      ref,
      () => ref.read(tasksRepositoryProvider).byId(taskId),
    );
    ref.read(openedTaskProvider.notifier).open(task);
  },
);
