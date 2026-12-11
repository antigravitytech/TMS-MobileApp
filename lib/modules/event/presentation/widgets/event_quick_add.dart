import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../router/tms_routes.dart';
import '../../../../shared/design/design_tokens.dart';
import '../../../../shared/design/quick_dial.dart';
import '../../../../shared/design/tms_icons.dart';
import '../../../workspace/domain/workspace_kind.dart';
import '../../../workspace/presentation/widgets/workspace_quick_add_actions.dart'
    show quickAddHeading;
import '../../../workspace/presentation/widgets/workspace_ui.dart';
import '../../application/event_controller.dart';

/// The prototype's event quick add, nearest the button first.
enum EventQuickAction {
  checkIn(
    'workspace_quick_add.check_in',
    TmsIcons.badge,
    Color(0xffb3a8f2),
    EventTab.guests,
  ),
  seat(
    'workspace_quick_add.seat_guests',
    TmsIcons.seat,
    DesignColor.teal,
    EventTab.seating,
  ),
  payVendor(
    'workspace_quick_add.pay_vendor',
    TmsIcons.card,
    DesignColor.blue,
    EventTab.vendors,
  ),
  runDay(
    'workspace_quick_add.run_day',
    TmsIcons.clock,
    DesignColor.amber,
    EventTab.programme,
  ),
  guestList(
    'workspace_quick_add.guest_list',
    TmsIcons.people,
    DesignColor.rose,
    EventTab.guests,
  ),
  newTask(
    'workspace_quick_add.new_task',
    TmsIcons.checkSquare,
    DesignColor.green,
    null,
  );

  const EventQuickAction(this.label, this.icon, this.color, this.tab);

  final String label;
  final IconData icon;
  final Color color;

  /// The tab it opens, or null for the task composer.
  final EventTab? tab;

  /// Check in opens the guest list at the door.
  bool get door => this == checkIn;
}

/// Event quick add: check in, seating, vendors, the programme, the guest
/// list and a new task. On the event screen [onOpen] switches tabs in
/// place; from Home each opens the event screen on that tab.
class EventQuickAdd extends StatelessWidget {
  const EventQuickAdd({super.key, this.onOpen});

  final void Function(EventTab tab, {required bool door})? onOpen;

  void _open(BuildContext context, EventQuickAction action) {
    final tab = action.tab;
    if (tab == null) {
      TmsRoute.newTask.open(context);
    } else if (onOpen case final open?) {
      open(tab, door: action.door);
    } else {
      WorkspaceSection.values
          .byName(tab.name)
          .open(context, mode: action.door ? 'door' : null);
    }
  }

  @override
  Widget build(BuildContext context) => QuickDialFab<EventQuickAction>(
    tooltip: context.tr('workspace_quick_add.label'),
    closeLabel: context.tr('common.back'),
    eyebrow: context.tr('workspace_quick_add.label'),
    title: context.tr(quickAddHeading(WorkspaceKind.event)),
    items: (context) => [
      for (final action in EventQuickAction.values)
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
