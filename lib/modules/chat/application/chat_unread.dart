import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/environment.dart';
import '../../authentication/application/account_session.dart';
import '../data/chat_repository.dart';
import 'chat_directory.dart';

/// Unread messages for the Chat tab badge. Live chat asks the server's
/// unread summary, refreshed when the inbox reloads. Local previews add up
/// the inbox once Chat has loaded it, so the tab bar never loads fixtures.
final chatUnreadProvider = FutureProvider<int>((ref) async {
  if (!ref.watch(environmentProvider).isLive) {
    // ignore: deprecated_member_use
    if (!ref.exists(chatDirectoryProvider)) return 0;
    return ref.watch(chatDirectoryProvider).value?.unread ?? 0;
  }
  final repository = ref.watch(chatRepositoryProvider);
  return guardSession(ref, repository.unreadCount);
}, retry: (_, _) => null);
