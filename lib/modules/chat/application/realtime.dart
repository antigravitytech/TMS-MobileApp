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
import 'chat_shortcuts.dart';
import 'chat_thread.dart';
import 'chat_unread.dart';

/// Someone typing in a conversation, shown as a bubble of dots.
typedef ChatTypist = ({String id, String name, String? photo});

/// Who is typing in a conversation, in the order they started. Each entry
/// lasts until `expires_at`, a stop event, or their next message.
final conversationTypingProvider = NotifierProvider.autoDispose
    .family<ConversationTyping, List<ChatTypist>, String>(
      ConversationTyping.new,
    );

class ConversationTyping extends Notifier<List<ChatTypist>> {
  ConversationTyping(this.id);
  final String id;

  /// The server's default when a start event has no expiry.
  static const fallback = Duration(seconds: 6);
  final timers = <String, Timer>{};
  @override
  List<ChatTypist> build() {
    ref.onDispose(() {
      for (final t in timers.values) {
        t.cancel();
      }
    });
    return const [];
  }

  /// Shows [user] until [expiry], or hides them when [typing] is false.
  void update(ChatTypist user, {required bool typing, DateTime? expiry}) {
    timers.remove(user.id)?.cancel();
    final others = [
      for (final t in state)
        if (t.id != user.id) t,
    ];
    if (!typing) {
      state = others;
      return;
    }
    final now = DateTime.now();
    final left = expiry != null && expiry.isAfter(now)
        ? expiry.difference(now)
        : fallback;
    timers[user.id] = Timer(left, () => update(user, typing: false));
    state = state.any((t) => t.id == user.id)
        ? [for (final t in state) t.id == user.id ? user : t]
        : [...others, user];
  }
}

/// A typist from a realtime `user` or message `sender`.
ChatTypist? chatTypist(Object? user) {
  if (user is! Map || user['id'] is! String) return null;
  final name = [
    user['first_name'],
    user['last_name'],
  ].whereType<String>().where((part) => part.trim().isNotEmpty).join(' ');
  return (
    id: user['id'] as String,
    name: name.isEmpty ? (user['email'] as String? ?? '') : name,
    photo: user['photo'] as String?,
  );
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
      if (chatTypist(data['user']) case final user?) {
        final started = type.endsWith('started');
        ref
            .read(conversationTypingProvider(conversation).notifier)
            .update(
              user,
              typing: started,
              expiry: started
                  ? DateTime.tryParse(data['expires_at'] as String? ?? '')
                  : null,
            );
      }
      return;
    }
    if (type == 'chat.message.created' && conversation is String) {
      // A message sent or received ranks its chat up in the share sheet.
      final message = data['message'];
      // A message from someone ends their typing bubble.
      final typing = conversationTypingProvider(conversation);
      if (message is Map && ref.read(typing.exists)) {
        if (chatTypist(message['sender']) case final sender?) {
          ref.read(typing.notifier).update(sender, typing: false);
        }
      }
      final workspace = data['workspace_id'];
      unawaited(
        ref
            .read(chatShortcutsProvider)
            .touch(
              conversation,
              workspaceId: workspace is String ? workspace : null,
              messageId: message is Map ? message['id'] as String? : null,
            ),
      );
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
