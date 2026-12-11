import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/network_calls_repository.dart';
import '../../../shared/widgets/tms_member_picker.dart' show TmsMember;
import '../../home/application/live_home.dart';
import '../../workspace/domain/local_workspace.dart';
import 'live_event_board_repository.dart';

/// Checklist statuses on the Space API, in stage order: to do, in
/// progress, done.
const eventChecklistStatuses = ['open', 'doing', 'done'];

/// A checklist to-do: what needs doing, who does it (a user id), when by.
typedef EventTodo = ({String title, String? owner, DateTime? due, String note});

final eventBoardRepositoryProvider = Provider<EventBoardRepository>(
  (ref) => LiveEventBoardRepository(
    ref.watch(networkCallsRepositoryProvider),
    ref.watch(activeLiveWorkspaceProvider),
  ),
);

/// The event's `prep` checklist and `notices` on the Space API. Each call
/// returns the projected space, whose `prep` and `notices` records the
/// board shows.
abstract interface class EventBoardRepository {
  Future<LocalWorkspace> load(String workspaceId);

  /// Active workspace members, for picking who does a to-do.
  Future<List<TmsMember>> members(String workspaceId);
  Future<LocalWorkspace> addTodo(String workspaceId, EventTodo todo);
  Future<LocalWorkspace> setTodoStage(String workspaceId, String id, int stage);
  Future<LocalWorkspace> removeTodo(String workspaceId, String id);
  Future<LocalWorkspace> postNotice(String workspaceId, String text);
  Future<LocalWorkspace> removeNotice(String workspaceId, String id);
}
