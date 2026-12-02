import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../router/tms_routes.dart';
import '../../authentication/application/account_session.dart';
import '../../tasks/application/tasks_controller.dart';
import '../../tasks/data/tasks_repository.dart';
import '../../chat/application/chat_session.dart';
import '../../chat/data/chat_directory.dart';
import '../../workspace/application/workspace_preview.dart';
import '../../home/application/live_home.dart';
import '../../workspace/domain/workspace_kind.dart';
import '../data/live_notifications_repository.dart';
import '../data/notification_previews.dart';

final openNotificationProvider =
    Provider<Future<TmsRoute> Function(NotificationPreview)>((ref) {
      return (notification) async {
        ref.read(workspacePreviewProvider).markRead([notification.id]);
        switch (notification.kind) {
          case NotificationKind.review:
            final id = notification.taskId;
            if (id == null) return TmsRoute.approvals;
            final task = await ref.read(tasksRepositoryProvider).byId(id);
            if (!ref.mounted) return TmsRoute.approvals;
            ref.read(openedTaskProvider.notifier).open(task);
            return TmsRoute.task;
          case NotificationKind.birthday:
            return TmsRoute.birthdays;
          case NotificationKind.mention:
            final directory = await ref
                .read(chatDirectoryProvider.future)
                .then<ChatDirectory?>(
                  (directory) => directory,
                  onError: (Object _) => null,
                );
            if (!ref.mounted || directory == null) return TmsRoute.chat;
            final thread = directory.recent
                .where((item) => item.initials == notification.initials)
                .firstOrNull;
            if (thread == null) return TmsRoute.chat;
            ref
                .read(chatSessionProvider(directory.workspace).notifier)
                .open(thread);
            return TmsRoute.conversation;
        }
      };
    });

/// Resolves the server's target without changing the active workspace.
Future<String?> resolveLiveNotification(
  Ref ref,
  String workspaceId,
  LiveNotification item,
) async {
  if (item.kind == 'calendar_meeting') {
    return Uri(
      path: TmsRoute.calendar.path,
      queryParameters: item.meetingId == null
          ? null
          : {'meeting': item.meetingId!},
    ).toString();
  }
  if (item.conversationId case final id? when id.isNotEmpty) {
    return Uri(
      path: TmsRoute.conversation.path,
      queryParameters: {
        'conversation': id,
        'workspace': item.conversationWorkspaceId ?? workspaceId,
      },
    ).toString();
  }
  if (item.taskId case final id? when id.isNotEmpty) {
    final task = await guardSession(
      ref,
      () => ref.read(tasksRepositoryProvider).byId(id),
    );
    if (!ref.mounted ||
        ref.read(activeLiveWorkspaceProvider)?.id != workspaceId) {
      return null;
    }
    ref.read(openedTaskProvider.notifier).open(task);
    return TmsRoute.task.path;
  }

  final workspace = ref.read(activeLiveWorkspaceProvider);
  switch (item.kind) {
    case 'school_item' when workspace?.kind == 'family':
      return _sectionPath(WorkspaceSection.school);
    case 'event_rsvp'
        when workspace?.subtype == 'event' || workspace?.kind == 'event':
      return _sectionPath(WorkspaceSection.guests);
  }

  final route = switch (item.kind) {
    'task_submitted' ||
    'task_returned' ||
    'task_approved' => TmsRoute.approvals,
    'birthday_today' || 'birthday_calendar' => TmsRoute.birthdays,
    'attendance_late_limit' => TmsRoute.attendance,
    'guest_arrived' || 'guest_hold_over' => TmsRoute.visitors,
    final kind when kind.startsWith('routine_') => TmsRoute.reports,
    final kind when kind.startsWith('invite_') => TmsRoute.more,
    final kind when kind.startsWith('task_') => TmsRoute.tasks,
    final kind when kind.startsWith('chat_') => TmsRoute.chat,
    _ => null,
  };
  return route?.path;
}

String _sectionPath(WorkspaceSection section) => Uri(
  path: TmsRoute.workspacePlan.path,
  queryParameters: {'section': section.name},
).toString();
