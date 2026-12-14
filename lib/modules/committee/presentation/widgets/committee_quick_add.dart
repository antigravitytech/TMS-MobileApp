import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../router/tms_routes.dart';
import '../../../../shared/design/design_tokens.dart';
import '../../../../shared/design/quick_dial.dart';
import '../../../../shared/design/tms_icons.dart';
import '../../../polls/presentation/new_poll_sheet.dart';
import '../../../workspace/domain/workspace_kind.dart';
import '../../../workspace/presentation/widgets/workspace_quick_add_actions.dart'
    show quickAddHeading;
import '../../application/committee_controller.dart';
import 'committee_add_sheet.dart';

/// The prototype's committee quick add, nearest the button first.
enum CommitteeQuickAction {
  meeting(
    'workspace_quick_add.schedule_meeting',
    TmsIcons.calendar,
    Color(0xffb3a8f2),
    CommitteeTab.meetings,
  ),
  action(
    'workspace_quick_add.action_item',
    TmsIcons.check,
    DesignColor.teal,
    CommitteeTab.actions,
  ),
  minutes(
    'workspace_quick_add.take_minutes',
    TmsIcons.file,
    DesignColor.blue,
    CommitteeTab.minutes,
  ),
  vote(
    'workspace_quick_add.put_to_vote',
    TmsIcons.barChart,
    DesignColor.amber,
    CommitteeTab.decisions,
  ),
  message('workspace_quick_add.message', TmsIcons.chat, DesignColor.rose, null),
  task(
    'workspace_quick_add.new_task',
    TmsIcons.checkSquare,
    DesignColor.green,
    null,
  );

  const CommitteeQuickAction(this.label, this.icon, this.color, this.tab);

  final String label;
  final IconData icon;
  final Color color;

  /// The tab its sheet belongs to; null for Message and New task.
  final CommitteeTab? tab;
}

/// Committee quick add: schedule a meeting, add an action item, take
/// minutes, put a question to a vote, message the committee or create a
/// task. Each create action opens its sheet right away; on the committee
/// screen [onTab] also switches to that tab, so the new item is in view.
class CommitteeQuickAdd extends StatelessWidget {
  const CommitteeQuickAdd({super.key, required this.workspaceId, this.onTab});

  final String workspaceId;
  final ValueChanged<CommitteeTab>? onTab;

  void _open(BuildContext context, CommitteeQuickAction action) {
    final tab = action.tab;
    if (tab != null) onTab?.call(tab);
    switch (action) {
      case CommitteeQuickAction.message:
        TmsRoute.chat.open(context);
      case CommitteeQuickAction.task:
        TmsRoute.newTask.open(context);
      case CommitteeQuickAction.vote:
        showNewPollSheet(context, workspaceId);
      case _:
        showCommitteeAdd(
          context,
          workspaceId,
          WorkspaceSection.values.byName(tab!.name),
        );
    }
  }

  @override
  Widget build(BuildContext context) => QuickDialFab<CommitteeQuickAction>(
    tooltip: context.tr('workspace_quick_add.label'),
    closeLabel: context.tr('common.back'),
    eyebrow: context.tr('workspace_quick_add.label'),
    title: context.tr(quickAddHeading(WorkspaceKind.committee)),
    items: (context) => [
      for (final action in CommitteeQuickAction.values)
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
