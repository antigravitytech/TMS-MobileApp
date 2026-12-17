import 'dart:convert';

import 'package:dio/dio.dart' show FormData, MultipartFile;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/config/environment.dart';
import '../../../core/network/api_response.dart';
import '../../../core/network/network_calls_repository.dart';
import '../../authentication/application/account_session.dart';
import '../../authentication/domain/account.dart';
import '../../home/application/live_home.dart';
import '../../files/domain/file_item.dart';
import '../../workspace/application/workspace_preview.dart';
import '../domain/task.dart';
import '../domain/task_detail.dart';

part 'live_task_edits_repository.dart';
part 'live_tasks_repository.dart';
part 'mock_task_edits_repository.dart';
part 'task_edits_repository.dart';
part 'mock_tasks_repository.dart';
part 'task_creation_payload.dart';
part 'task_json.dart';

enum TaskOption { people, projects, teams }

final tasksRepositoryProvider = Provider<TasksRepository>((ref) {
  if (!ref.watch(environmentProvider).isLive) {
    // Home and chat open a task by selecting it in the preview.
    ref.watch(workspacePreviewProvider.select((p) => p.selectedTask?.id));
    return MockTasksRepository(ref.read(workspacePreviewProvider));
  }
  return LiveTasksRepository(
    ref.watch(networkCallsRepositoryProvider),
    workspace: ref.watch(activeLiveWorkspaceProvider),
    me: ref.watch(accountSessionProvider),
  );
});

abstract class TasksRepository {
  /// The task another screen asked to open, when it isn't known by id.
  TaskItem? get opened;

  /// One page of tasks for [scope]. Page 1 also carries the tab counts.
  Future<TaskList> list(TaskScope scope, {int page = 1});

  /// One task by id, for screens that only know its id.
  Future<TaskItem> byId(String id);

  /// A project's newest tasks, or the ones that match [search].
  Future<List<TaskItem>> projectTasks(String projectId, {String search = ''});

  /// A task's tabs, each loaded only when its tab is shown.
  Future<List<TaskActivity>> activity(TaskItem task);
  Future<List<TaskComment>> comments(TaskItem task);
  Future<List<TaskFile>> files(TaskItem task);
  Future<void> uploadAttachment(TaskItem task, PickedFile file);

  Future<TaskItem> start(TaskItem task);
  Future<TaskItem> submit(TaskItem task, String note);
  Future<TaskItem> complete(TaskItem task);

  /// Posts a comment. [mentions] are user ids tagged with `@`; they're
  /// told even when they don't watch the task.
  Future<TaskComment> comment(
    TaskItem task,
    String body, {
    List<String> mentions = const [],
  });

  /// Submitted tasks I approve, and how reviews are going.
  Future<ReviewQueue> approvals();

  /// The assignee's note on their latest submission.
  Future<String> submissionNote(TaskItem task);

  /// What the reviewer said needs to change when they last returned it.
  Future<String> returnNote(TaskItem task);

  /// Approves the task; [comment] is the reviewer's closing word.
  Future<void> approve(TaskItem task, {String comment = ''});

  /// Sends the task back; [note] says what needs to change.
  Future<void> returnTask(TaskItem task, String note);

  Future<TaskOptions> options({
    Set<TaskOption> include = const {
      TaskOption.people,
      TaskOption.projects,
      TaskOption.teams,
    },
  });
  Future<TaskItem> create(TaskDraft draft);
}

extension PlanTaskLookup on TasksRepository {
  /// The task a project plan row created, for rows saved without its id:
  /// the same title for the same person in the same project. Null when
  /// there is none.
  Future<TaskItem?> planTask({
    required String projectId,
    required String title,
    required String owner,
  }) async {
    final name = title.trim().toLowerCase();
    final same = [
      for (final t in await projectTasks(projectId, search: title))
        if (t.title.trim().toLowerCase() == name) t,
    ];
    return same.where((t) => t.assignee?.id == owner).firstOrNull ??
        same.firstOrNull;
  }
}
