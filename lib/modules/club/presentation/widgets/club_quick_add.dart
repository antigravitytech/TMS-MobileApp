import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../router/tms_routes.dart';
import '../../../../shared/design/design_tokens.dart';
import '../../../../shared/design/quick_dial.dart';
import '../../../../shared/design/tms_icons.dart';
import '../../../workspace/domain/workspace_kind.dart';
import '../../../workspace/presentation/widgets/workspace_ui.dart';
import '../../../workspace/presentation/widgets/workspace_quick_add_actions.dart'
    show quickAddHeading;
import '../../application/club_controller.dart';
import 'club_add_sheet.dart';

/// The prototype's club quick add, nearest the button first.
enum ClubQuickAction {
  attendance(
    'workspace_quick_add.take_attendance',
    TmsIcons.people,
    Color(0xffb3a8f2),
    ClubTab.attendance,
  ),
  fee(
    'workspace_quick_add.record_fee',
    TmsIcons.card,
    DesignColor.teal,
    ClubTab.fees,
  ),
  session(
    'workspace_quick_add.add_session',
    TmsIcons.calendar,
    DesignColor.blue,
    ClubTab.sessions,
  ),
  notice(
    'workspace_quick_add.post_notice',
    TmsIcons.announcement,
    DesignColor.amber,
    ClubTab.notices,
  ),
  message('workspace_quick_add.message', TmsIcons.chat, DesignColor.rose, null),
  task(
    'workspace_quick_add.new_task',
    TmsIcons.checkSquare,
    DesignColor.green,
    null,
  );

  const ClubQuickAction(this.label, this.icon, this.color, this.tab);

  final String label;
  final IconData icon;
  final Color color;

  /// The tab it belongs to; null for Message and New task.
  final ClubTab? tab;
}

/// Club quick add: take attendance, record a fee, add a session, post a
/// notice, message the club or create a task. Take attendance opens the
/// attendance list, where members are marked; the others open their sheet
/// right away. On the club screen [onTab] also switches to the action's
/// tab, so the new item is in view.
class ClubQuickAdd extends StatelessWidget {
  const ClubQuickAdd({super.key, required this.workspaceId, this.onTab});

  final String workspaceId;
  final ValueChanged<ClubTab>? onTab;

  void _open(BuildContext context, ClubQuickAction action) {
    final tab = action.tab;
    if (tab != null) onTab?.call(tab);
    switch (action) {
      case ClubQuickAction.message:
        TmsRoute.chat.open(context);
      case ClubQuickAction.task:
        TmsRoute.newTask.open(context);
      case ClubQuickAction.attendance:
        if (onTab == null) WorkspaceSection.attendance.open(context);
      case _:
        showClubAdd(context, workspaceId, tab!);
    }
  }

  @override
  Widget build(BuildContext context) => QuickDialFab<ClubQuickAction>(
    tooltip: context.tr('workspace_quick_add.label'),
    closeLabel: context.tr('common.back'),
    eyebrow: context.tr('workspace_quick_add.label'),
    title: context.tr(quickAddHeading(WorkspaceKind.club)),
    items: (context) => [
      for (final action in ClubQuickAction.values)
        QuickDialItem(
          label: context.tr(action.label),
          icon: action.icon,
          color: action.color,
          value: action,
        ),
    ],
    onSelected: (action) => _open(context, action),
  );
}
