import 'package:auto_route/auto_route.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../router/tms_routes.dart';
import '../../../shared/design/design_widgets.dart';
import '../../../shared/design/tms_icons.dart';
import '../../../shared/kit/kit.dart';
import '../../../shared/kit/kit_visuals.dart';
import '../../authentication/domain/account.dart';
import '../../authentication/presentation/widgets/account_action_form.dart';
import '../../bills/presentation/widgets/bills_widgets.dart' show naira;
import '../../home/data/live_dashboard_data.dart';
import '../../home/data/live_space_projection.dart' show dashboardKobo;
import '../../specials/presentation/special_home_shell.dart';
import '../../workspace/domain/local_workspace.dart';
import '../../workspace/domain/workspace_kind.dart';
import '../../workspace/presentation/widgets/workspace_quick_add.dart';
import '../application/event_controller.dart';
import '../application/event_space.dart';
import 'widgets/event_guests.dart';
import 'widgets/event_seating.dart';
import 'widgets/live_event_vendor_board.dart';
import 'widgets/live_event_programme_screen.dart';

part 'widgets/event_live_forms.dart';
part 'widgets/event_live_seating_forms.dart';

class EventQuickAdd extends StatelessWidget {
  const EventQuickAdd({super.key});

  @override
  Widget build(BuildContext context) => const WorkspaceQuickAdd(
    kind: WorkspaceKind.event,
    sections: {WorkspaceSection.vendors, WorkspaceSection.programme},
  );
}

/// Live event details, guest import and RSVP from the Event planner API.
/// Includes seating and door check-in.
class LiveEventScreen extends ConsumerWidget {
  const LiveEventScreen({
    super.key,
    required this.workspace,
    this.initial = EventTab.overview,
  });

  final LocalWorkspace workspace;
  final EventTab initial;

  static const tabs = [
    EventTab.overview,
    EventTab.guests,
    EventTab.seating,
    EventTab.vendors,
    EventTab.programme,
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tabState = eventControllerProvider((
      workspace.id,
      tabs.contains(initial) ? initial : EventTab.overview,
    ));
    final ui = ref.watch(tabState);
    final actions = ref.read(tabState.notifier);
    final provider = eventSpaceProvider(workspace.id);

    return SpecialHomeShell<EventTab>(
      workspace: workspace,
      logoColor: KitColor.avatar(4),
      leading: DesignIcon(
        icon: TmsIcons.chevronBack,
        label: context.tr('common.back'),
        onPressed: () async {
          if (!await context.router.maybePop() && context.mounted) {
            TmsRoute.home.reset(context);
          }
        },
      ),
      openAccount: () => TmsRoute.account.open(context),
      tabs: tabs,
      selected: ui.tab,
      label: (tab) => context.tr('event.tabs.${tab.name}'),
      onTab: actions.tab,
      body: ui.tab == EventTab.vendors
          ? LiveEventVendorBoard(workspaceId: workspace.id)
          : ui.tab == EventTab.programme
          ? LiveEventProgrammeScreen(workspaceId: workspace.id)
          : Consumer(
              builder: (context, ref, _) {
                final snapshot = ref.watch(provider);
                final controller = ref.read(provider.notifier);
                return snapshot.when(
                  loading: () =>
                      const Center(child: CircularProgressIndicator()),
                  error: (error, _) => ListView(
                    padding: const EdgeInsets.all(20),
                    children: [
                      DesignLabel(_eventError(context, error)),
                      OutlinedButton(
                        onPressed: () => ref.invalidate(provider),
                        child: Text(context.tr('workspaces.try_again')),
                      ),
                    ],
                  ),
                  data: (state) {
                    final busy = state.saving || snapshot.isLoading;
                    final view = EventView(
                      state.snapshot.workspace,
                      DateTime.now(),
                      live: true,
                    );
                    return RefreshIndicator(
                      onRefresh: () => busy
                          ? Future.value()
                          : ref
                                .refresh(provider.future)
                                .then<void>(
                                  (_) {},
                                  onError: (Object _, StackTrace _) {},
                                ),
                      child: switch (ui.tab) {
                        EventTab.guests => EventGuests(
                          view: view,
                          state: ui,
                          actions: actions,
                          canShare: false,
                          busy: busy,
                          onCheckIn: (guest) => _runSeatingAction(
                            context,
                            () => controller.toggleCheckIn(guest),
                          ),
                          importGuests: (lines) async {
                            try {
                              await controller.importGuests(lines);
                              return true;
                            } on Exception {
                              return false;
                            }
                          },
                          onGuest: (guest) =>
                              _showGuestSheet(context, workspace.id, guest),
                        ),
                        EventTab.seating => EventSeating(
                          view: view,
                          state: ui,
                          actions: actions,
                          busy: busy,
                          onSeat: (guest, table) => _runSeatingAction(
                            context,
                            () => controller.setTable(guest, table.id),
                          ),
                          onUnseat: (guest) => _runSeatingAction(
                            context,
                            () => controller.setTable(guest, null),
                          ),
                          onAddTable: () =>
                              _showTableForm(context, workspace.id),
                          onEditTable: (table) =>
                              _showTableForm(context, workspace.id, table),
                          onRemoveTable: (table) =>
                              _confirmTableRemoval(context, table, controller),
                        ),
                        _ => _EventDetails(
                          workspaceId: workspace.id,
                          event: state.snapshot.event,
                          view: view,
                          busy: busy,
                        ),
                      },
                    );
                  },
                );
              },
            ),
    );
  }
}

Future<bool> _runSeatingAction(
  BuildContext context,
  Future<void> Function() write,
) async {
  try {
    await write();
    return true;
  } on Exception catch (error) {
    if (context.mounted) designToast(context, _eventError(context, error));
    return false;
  }
}

String _eventError(BuildContext context, Object error) => switch (error) {
  EventInputError.name => context.tr('event.live.name_required'),
  EventInputError.capacity => context.tr('event.live.capacity_invalid'),
  EventInputError.budget => context.tr('event.live.budget_invalid'),
  EventInputError.time => context.tr('church.live.time_invalid'),
  EventInputError.guests => context.tr('workspaces.invalid_guest_list'),
  EventInputError.rsvp ||
  EventInputError.changed => context.tr('event.live.changed'),
  EventInputError.tableName => context.tr('event.live.table_name_required'),
  EventInputError.tableSeats => context.tr('event.live.table_seats_required'),
  EventInputError.tablePosition => context.tr(
    'event.live.table_position_invalid',
  ),
  EventInputError.tableFull => context.tr('workspaces.table_full'),
  EventInputError.tableOccupied => context.tr('event.live.table_occupied'),
  AccountFailure() => accountErrorMessage(context, error),
  _ => context.tr('workspaces.try_again'),
};
