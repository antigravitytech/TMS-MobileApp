import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/config/environment.dart';
import '../../../core/services/realtime_service.dart';
import '../../authentication/application/account_session.dart';
import '../../calendar/application/calendar_controller.dart';
import '../../chores/application/chores_controller.dart';
import '../../school/application/school_controller.dart';
import '../../calendar/application/calendar_feed.dart';
import '../../notifications/application/live_notifications.dart';
import '../../admin/application/admin_controller.dart';
import '../../profile/application/profile_controller.dart';
import '../../visitors/application/visitors_controller.dart';
import 'chat_directory.dart';
import 'chat_thread.dart';
import 'chat_unread.dart';

final conversationTypingProvider = NotifierProvider.autoDispose
    .family<ConversationTyping, bool, String>(ConversationTyping.new);

class ConversationTyping extends Notifier<bool> {
  ConversationTyping(this.id);
  final String id;
  final timers = <String, Timer>{};
  @override
  bool build() {
    ref.onDispose(() {
      for (final t in timers.values) {
        t.cancel();
      }
    });
    return false;
  }

  void update(String user, DateTime? expiry) {
    timers.remove(user)?.cancel();
    if (expiry != null && expiry.isAfter(DateTime.now())) {
      timers[user] = Timer(expiry.difference(DateTime.now()), () {
        timers.remove(user);
        state = timers.isNotEmpty;
      });
    }
    state = timers.isNotEmpty;
  }
}

final realtimeProvider = Provider<RealtimeService?>((ref) {
  final environment = ref.watch(environmentProvider);
  if (!environment.isLive ||
      ref.watch(accountSessionProvider.select((a) => a?.id)) == null) {
    return null;
  }
  final base = Uri.tryParse(environment.apiBaseUrl);
  if (base == null) return null;
  final service = RealtimeService(base, (type, data) {
    if (!ref.mounted) return;
    final ready = type == 'connection.ready';
    final conversation = data['conversation_id'];
    if (type.startsWith('chat.typing.') && conversation is String) {
      final user = data['user'];
      final provider = conversationTypingProvider(conversation);
      if (user is Map && user['id'] is String) {
        ref
            .read(provider.notifier)
            .update(
              user['id'] as String,
              type.endsWith('started')
                  ? DateTime.tryParse(data['expires_at'] as String? ?? '')
                  : null,
            );
      }
      return;
    }
    if (ready || type.startsWith('chat.') || type == 'presence.updated') {
      ref.invalidate(chatDirectoryProvider);
      ref.invalidate(chatUnreadProvider);
      if (conversation is String) {
        ref.invalidate(chatThreadProvider(conversation));
      } else if (ready) {
        ref.invalidate(chatThreadProvider);
      }
    }
    if (ready || type.startsWith('notification.')) {
      ref.invalidate(notificationUnreadProvider);
      ref.invalidate(notificationTotalProvider);
      ref.invalidate(liveNotificationsProvider);
      final notification = data['notification'];
      final kind = notification is Map ? notification['kind'] : null;
      // Family work arrives only as notifications; refresh the boards
      // behind the tab-bar counts.
      ref.invalidate(choresBoardProvider);
      final space = notification is Map ? notification['workspace_id'] : null;
      if (space is String && ref.read(schoolControllerProvider(space).exists)) {
        unawaited(ref.read(schoolControllerProvider(space)).load());
      }
      if (ready || kind == 'calendar_meeting') {
        ref.invalidate(calendarFeedProvider);
        ref.invalidate(meetingsProvider);
        ref.invalidate(meetingDetailProvider);
      }
      if (ready || kind == 'guest_arrived' || kind == 'guest_hold_over') {
        ref.invalidate(visitorsProvider);
        ref.invalidate(frontDeskProvider);
      }
    }
    if (ready || type == 'presence.updated') {
      ref.invalidate(membersProvider);
      ref.invalidate(myPresenceProvider);
    }
  });
  ref.onDispose(service.dispose);
  unawaited(service.connect());
  return service;
});
