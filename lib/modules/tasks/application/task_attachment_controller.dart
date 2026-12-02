import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_response.dart';
import '../../../core/services/media_service.dart';
import '../../authentication/application/account_session.dart';
import '../../authentication/domain/account.dart';
import '../../files/application/files_controller.dart';
import '../../files/domain/file_item.dart';
import '../../home/application/live_home.dart';
import '../data/tasks_repository.dart';
import '../domain/task.dart';
import 'tasks_controller.dart';

enum TaskAttachmentOutcome { uploaded, cancelled, pickerFailed }

final taskAttachmentProvider = NotifierProvider.autoDispose
    .family<TaskAttachmentController, bool, TaskItem>(
      TaskAttachmentController.new,
    );

class TaskAttachmentController extends Notifier<bool> {
  TaskAttachmentController(this.task);

  final TaskItem task;

  @override
  bool build() => false;

  Future<TaskAttachmentOutcome> attach() async {
    if (state || !task.permissions.canUpload) {
      return TaskAttachmentOutcome.cancelled;
    }
    state = true;
    final keepAlive = ref.keepAlive();
    final revision = ref.read(accountSessionProvider.notifier).revision;
    final workspace = ref.read(activeLiveWorkspaceProvider)?.id;
    try {
      PickedFile? pickedFile;
      try {
        pickedFile = await MediaService.pickLocalDocument();
      } catch (_) {
        return TaskAttachmentOutcome.pickerFailed;
      }
      final file = pickedFile;
      if (file == null) return TaskAttachmentOutcome.cancelled;
      if (!ref.mounted ||
          revision != ref.read(accountSessionProvider.notifier).revision ||
          workspace != ref.read(activeLiveWorkspaceProvider)?.id) {
        throw const AccountFailure(NetworkFailureType.cancelled);
      }
      await guardSession(
        ref,
        () => ref.read(tasksRepositoryProvider).uploadAttachment(task, file),
      );
      if (ref.mounted) {
        ref.invalidate(taskFilesProvider(task));
        ref.invalidate(taskActivityProvider(task));
        ref.invalidate(filesProvider);
      }
      return TaskAttachmentOutcome.uploaded;
    } finally {
      if (ref.mounted) state = false;
      keepAlive.close();
    }
  }
}
