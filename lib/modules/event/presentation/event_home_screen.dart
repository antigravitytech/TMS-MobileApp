import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/environment.dart';
import '../../specials/presentation/special_home_shell.dart';
import '../../workspace/domain/local_workspace.dart';
import '../../../shared/kit/kit.dart';
import '../application/event_controller.dart';
import 'live_event_screen.dart';
import 'widgets/event_guests.dart';
import 'widgets/event_overview.dart';
import 'widgets/event_programme.dart';
import 'widgets/event_vendors.dart';
import 'widgets/event_seating.dart';

/// Chinwe & Dayo's wedding: five tabs on the shared Specials shell.
class EventHomeScreen extends ConsumerWidget {
  const EventHomeScreen({
    super.key,
    required this.workspace,
    this.initial = EventTab.overview,
    this.door = false,
  });
  final LocalWorkspace workspace;
  final EventTab initial;

  /// Opens the guest list at door check-in.
  final bool door;

  /// The preview's tabs; the checklist and notices are live only.
  static const _tabs = [
    EventTab.overview,
    EventTab.guests,
    EventTab.seating,
    EventTab.vendors,
    EventTab.programme,
  ];

  @override
  Widget build(BuildContext c, WidgetRef ref) {
    if (ref.watch(environmentProvider).isLive) {
      return LiveEventScreen(
        workspace: workspace,
        initial: initial,
        door: door,
      );
    }
    final args = (
      workspace.id,
      _tabs.contains(initial) ? initial : EventTab.overview,
      door,
    );
    final state = ref.watch(eventControllerProvider(args));
    final actions = ref.read(eventControllerProvider(args).notifier);
    final view = ref.watch(eventViewProvider(workspace.id));
    return SpecialHomeShell<EventTab>(
      workspace: workspace,
      logoColor: KitColor.avatar(4),
      logo: view?.info?.fields['hosts'] == null
          ? null
          : kitPerson(view!.info!.fields['hosts']!).$1,
      tabs: _tabs,
      quickAdd: EventQuickAdd(onOpen: actions.open),
      selected: state.tab,
      label: (t) => c.tr('event.tabs.${t.name}'),
      onTab: actions.tab,
      body: view == null
          ? const SizedBox()
          : switch (state.tab) {
              EventTab.overview => EventOverview(
                view: view,
                onTab: actions.tab,
              ),
              EventTab.guests => EventGuests(
                view: view,
                state: state,
                actions: actions,
              ),
              EventTab.seating => EventSeating(
                view: view,
                state: state,
                actions: actions,
              ),
              EventTab.vendors => EventVendors(view: view, actions: actions),
              EventTab.programme => EventProgramme(
                view: view,
                state: state,
                actions: actions,
              ),
              EventTab.checklist || EventTab.notices => const SizedBox(),
            },
    );
  }
}
