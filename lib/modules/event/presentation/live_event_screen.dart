import 'package:auto_route/auto_route.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../router/tms_routes.dart';
import '../../../shared/design/design_tokens.dart';
import '../../../shared/design/design_widgets.dart';
import '../../../shared/design/tms_icons.dart';
import '../../../shared/kit/kit.dart';
import '../../../shared/widgets/tms_button.dart';
import '../../notifications/presentation/widgets/live_notification_bell.dart';
import '../../specials/presentation/special_home_shell.dart';
import '../../workspace/domain/local_workspace.dart';
import '../../workspace/domain/workspace_kind.dart';
import '../application/event_controller.dart';
import '../application/event_space.dart';
import 'widgets/event_details_form.dart';
import 'widgets/event_guest_form.dart';
import 'widgets/event_guests.dart';
import 'widgets/event_quick_add.dart';
import 'widgets/event_seating.dart';
import 'widgets/live_event_board.dart';
import 'widgets/live_event_vendor_board.dart';
import 'widgets/live_event_programme_screen.dart';

export 'widgets/event_quick_add.dart';

part 'widgets/event_live_forms.dart';
part 'widgets/event_live_seating_forms.dart';

/// Live event guests, seating, vendors and programme from the Event
/// planner API, with the checklist and notices from the Space API. Opens
/// with the same header, quick add and bar as the event's Home.
class LiveEventScreen extends ConsumerWidget {
  const LiveEventScreen({
    super.key,
    required this.workspace,
    this.initial = EventTab.guests,
    this.door = false,
  });

  final LocalWorkspace workspace;
  final EventTab initial;

  /// Opens the guest list at door check-in.
  final bool door;

  /// Overview goes back to Home, where the event's overview lives.
  static const tabs = [
    EventTab.overview,
    EventTab.guests,
    EventTab.seating,
    EventTab.vendors,
    EventTab.programme,
    EventTab.checklist,
    EventTab.notices,
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tabState = eventControllerProvider((
      workspace.id,
      tabs.contains(initial) && initial != EventTab.overview
          ? initial
          : EventTab.guests,
      door,
    ));
    final ui = ref.watch(tabState);
    final actions = ref.read(tabState.notifier);
    final provider = eventSpaceProvider(workspace.id);
    Future<void> back() async {
      if (!await context.router.maybePop() && context.mounted) {
        TmsRoute.home.reset(context);
      }
    }

    return SpecialHomeShell<EventTab>(
      workspace: workspace,
      logoColor: KitColor.avatar(4),
      notificationBell: LiveNotificationBell(workspaceId: workspace.id),
      profileAction: const SpecialSearchButton(),
      onIdentityTap: () => TmsRoute.profile.open(context),
      quickAdd: EventQuickAdd(onOpen: actions.open),
      tabs: tabs,
      selected: ui.tab,
      label: (tab) => context.tr('event.tabs.${tab.name}'),
      onTab: (tab) => tab == EventTab.overview ? back() : actions.tab(tab),
      body: switch (ui.tab) {
        EventTab.vendors => LiveEventVendorBoard(workspaceId: workspace.id),
        EventTab.programme => LiveEventProgrammeScreen(
          workspaceId: workspace.id,
        ),
        EventTab.checklist => LiveEventBoard(workspaceId: workspace.id),
        EventTab.notices => LiveEventBoard(
          workspaceId: workspace.id,
          notices: true,
        ),
        _ => Consumer(
          builder: (context, ref, _) {
            final snapshot = ref.watch(provider);
            final controller = ref.read(provider.notifier);
            return snapshot.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (error, _) => ListView(
                padding: const EdgeInsets.all(DesignSpace.page),
                children: [
                  DesignLabel(eventErrorMessage(context, error)),
                  const SizedBox(height: DesignSpace.item),
                  TmsButton(
                    label: context.tr('workspaces.try_again'),
                    outlined: true,
                    onPressed: () => ref.invalidate(provider),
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
                  child: ui.tab == EventTab.seating
                      ? EventSeating(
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
                        )
                      : EventGuests(
                          view: view,
                          state: ui,
                          actions: actions,
                          canShare: false,
                          busy: busy,
                          onCheckIn: (guest) => _runSeatingAction(
                            context,
                            () => controller.toggleCheckIn(guest),
                          ),
                          groups: eventList(state.snapshot.event, 'groups'),
                          onBulk: (guests, action, extra) => _runSeatingAction(
                            context,
                            () => controller.bulk(guests, action, extra),
                          ),
                          onAdd: () =>
                              showEventGuestForm(context, workspace.id),
                          importGuests: (lines, group) async {
                            try {
                              await controller.importGuests(
                                lines,
                                group: group,
                              );
                              return true;
                            } on Exception {
                              return false;
                            }
                          },
                          onGuest: (guest) =>
                              _showGuestSheet(context, workspace.id, guest),
                        ),
                );
              },
            );
          },
        ),
      },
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

String _eventError(BuildContext context, Object error) =>
    eventErrorMessage(context, error);
