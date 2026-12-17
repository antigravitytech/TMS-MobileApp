import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../authentication/application/account_session.dart';
import '../../files/data/files_repository.dart';
import '../../files/domain/file_item.dart';
import '../../tasks/data/tasks_repository.dart';
import '../../tasks/domain/task.dart';
import 'project_detail_controller.dart';

/// Every real task on a project, its plan's included.
final projectTasksProvider = FutureProvider.autoDispose
    .family<List<TaskItem>, String>(
      (ref, projectId) => guardSession(
        ref,
        () => ref.watch(tasksRepositoryProvider).projectTasks(projectId),
      ),
      retry: (_, _) => null,
    );

/// Tasks given on a project outside its plan, from New task or chat. Rows
/// saved before plans kept their task's id are matched by title and person.
final otherTasksProvider = Provider.autoDispose.family<List<TaskItem>, String>((
  ref,
  projectId,
) {
  final plan = ref.watch(projectDetailProvider(projectId)).value?.plan;
  if (plan == null) return const [];
  final linked = {
    for (final t in plan.tasks) ...[t.id, ?t.taskId],
  };
  final named = {
    for (final t in plan.tasks)
      if (t.taskId == null) '${t.owner}|${t.title}',
  };
  return [
    for (final t
        in ref.watch(projectTasksProvider(projectId)).value ??
            const <TaskItem>[])
      if (!linked.contains(t.id) &&
          !named.contains('${t.assignee?.id}|${t.title}'))
        t,
  ];
});

/// Files attached to the project's tasks.
final projectLibraryProvider = FutureProvider.autoDispose
    .family<List<FileItem>, String>(
      (ref, projectId) => guardSession(
        ref,
        () => ref.watch(filesRepositoryProvider).list(projectId: projectId),
      ),
      retry: (_, _) => null,
    );
