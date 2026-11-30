import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../modules/approvals/application/approvals_controller.dart';
import '../modules/chat/application/chat_unread.dart';
import 'tms_routes.dart';

/// Live counts for bottom navigation tabs; null keeps a tab's own badge.
final navigationBadgeProvider = Provider.family<int?, TmsRoute>(
  (ref, route) => switch (route) {
    TmsRoute.chat => ref.watch(chatUnreadProvider).value ?? 0,
    TmsRoute.approvals => ref.watch(pendingApprovalsProvider),
    _ => null,
  },
);
