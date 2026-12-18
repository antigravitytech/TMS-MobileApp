import 'package:auto_route/auto_route.dart';
import 'package:easy_localization/easy_localization.dart';
import '../../projects/presentation/widgets/project_invite_card.dart';
import '../../../shared/widgets/tms_chip.dart';
import '../../authentication/presentation/widgets/sign_out.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/environment.dart';
import '../../../router/tms_routes.dart';
import '../../authentication/application/account_session.dart';
import '../../authentication/domain/account.dart';
import '../../authentication/presentation/widgets/account_action_form.dart';
import '../../home/application/live_home.dart';
import '../../../shared/design/design_tokens.dart';
import '../../../shared/design/design_widgets.dart';
import '../../../shared/design/tms_icons.dart';
import '../../../shared/widgets/tms_avatar.dart';
import '../../workspace/application/workspace_preview.dart';
import '../application/live_notifications.dart';
import '../application/open_notification.dart';
import '../data/live_notifications_repository.dart';
import '../data/notification_previews.dart';
import '../domain/notification_filter.dart';
import '../../tasks/presentation/widgets/task_locked_sheet.dart';

part 'widgets/notification_widgets.dart';
part 'widgets/notification_appearance.dart';
part 'live_notifications_screen.dart';

class NotificationsScreen extends ConsumerStatefulWidget {
  const NotificationsScreen({super.key});
  @override
  ConsumerState<NotificationsScreen> createState() =>
      _NotificationsScreenState();
}

class _NotificationsScreenState extends ConsumerState<NotificationsScreen> {
  var filter = NotificationFilter.all;

  Future<void> open(NotificationPreview item) async {
    final route = await ref.read(openNotificationProvider)(item);
    if (mounted) route.open(context);
  }

  @override
  Widget build(BuildContext context) {
    if (ref.watch(environmentProvider).isLive) {
      return const _LiveNotificationsScreen();
    }
    final state = ref.watch(workspacePreviewProvider);
    final read = state.readNotifications;
    bool matches(NotificationPreview item, NotificationFilter tab) =>
        switch (tab) {
          NotificationFilter.all => true,
          NotificationFilter.mentions => item.kind == NotificationKind.mention,
          NotificationFilter.reviews => item.kind == NotificationKind.review,
          NotificationFilter.unread => !read.contains(item.id),
        };
    final shown = notificationPreviews.where((item) => matches(item, filter));
    final groups = {
      for (final day in NotificationDay.values)
        day: shown.where((item) => item.day == day).toList(),
    };
    return Scaffold(
      backgroundColor: context.background,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _NotificationHeader(
                  onMarkAll: read.length == notificationPreviews.length
                      ? null
                      : () => state.markRead(
                          notificationPreviews.map((item) => item.id),
                        ),
                ),
                _NotificationTabs(
                  selected: filter,
                  count: (tab) => notificationPreviews
                      .where((item) => matches(item, tab))
                      .length,
                  onSelect: (tab) => setState(() => filter = tab),
                ),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
                    children: [
                      for (final group in groups.entries)
                        if (group.value.isNotEmpty) ...[
                          Padding(
                            padding: const EdgeInsets.fromLTRB(4, 14, 4, 6),
                            child: Text(
                              context
                                  .tr(
                                    group.key == NotificationDay.today
                                        ? 'common.today'
                                        : 'notifications.yesterday',
                                  )
                                  .toUpperCase(),
                              style: TextStyle(
                                color: context.muted,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 1,
                              ),
                            ),
                          ),
                          for (final item in group.value)
                            _NotificationRow(
                              key: ValueKey(item.id),
                              item: item,
                              unread: !read.contains(item.id),
                              onTap: () => open(item),
                            ),
                        ],
                      if (shown.isEmpty)
                        DesignEntrance(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              vertical: 50,
                              horizontal: 10,
                            ),
                            child: Column(
                              spacing: 16,
                              children: [
                                Container(
                                  width: 64,
                                  height: 64,
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(22),
                                    color: DesignColor.green.withValues(
                                      alpha: .15,
                                    ),
                                    border: Border.all(
                                      color: DesignColor.green.withValues(
                                        alpha: .3,
                                      ),
                                    ),
                                  ),
                                  child: const Icon(
                                    TmsIcons.check,
                                    color: DesignColor.green,
                                    size: 30,
                                  ),
                                ),
                                Text(
                                  context.tr(
                                    'notifications.youre_all_caught_up',
                                  ),
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    fontSize: 17,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
