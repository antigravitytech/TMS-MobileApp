import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/config/environment.dart';
import '../../../../router/tms_routes.dart';
import '../../../../shared/design/design_widgets.dart';
import '../../../chat/application/chat_session.dart';
import '../../../chat/data/chat_directory.dart';
import '../../../chat/data/chat_repository.dart';
import '../../../chat/presentation/widgets/chat_widgets.dart'
    show chatErrorMessage;
import '../../domain/task.dart';

/// Opens the task's own conversation. Live mode starts it on first use,
/// with the assignee, assigner, approvers and creator; the preview opens
/// its reference conversation.
Future<void> openTaskConversation(
  BuildContext context,
  WidgetRef ref,
  TaskItem task,
) async {
  if (!ref.read(environmentProvider).isLive) {
    return TmsRoute.conversation.open(context);
  }
  try {
    final inbox = await ref.read(chatDirectoryProvider.future);
    final row = await ref.read(chatRepositoryProvider).startTask(task.id);
    if (!context.mounted) return;
    ref.read(chatSessionProvider(inbox.workspace).notifier).open(row);
    ref.invalidate(chatDirectoryProvider);
    TmsRoute.conversation.open(context);
  } catch (error) {
    if (context.mounted) designToast(context, chatErrorMessage(context, error));
  }
}
