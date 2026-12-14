import 'package:easy_localization/easy_localization.dart';
import '../../../../shared/widgets/tms_chip.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/design/design_tokens.dart';
import '../../../../shared/design/design_widgets.dart';
import '../../../../shared/design/tms_icons.dart';
import '../../../specials/presentation/widgets/special_widgets.dart';
import '../../../workspace/application/local_workspaces.dart';
import '../../../workspace/domain/local_workspace.dart';
import '../../../workspace/domain/workspace_kind.dart';
import '../../../../shared/kit/kit_controls.dart';
import '../../../../shared/kit/kit.dart';
import '../../../../shared/kit/kit_visuals.dart';
import '../../../../shared/widgets/tms_search_field.dart';
import 'event_guest_bulk.dart';
import 'event_guest_import.dart';
import 'event_guest_row.dart';
import '../../../workspace/presentation/widgets/workspace_ui.dart';
import '../../application/event_controller.dart';
import 'event_guest_page.dart';

Color rsvpTone(BuildContext c, WorkspaceStatus s) => switch (s) {
  WorkspaceStatus.confirmed => KitColor.done,
  WorkspaceStatus.maybe => KitColor.submitted,
  WorkspaceStatus.pending => KitColor.progress,
  WorkspaceStatus.declined => KitColor.overdue,
  _ => c.muted,
};

class EventGuests extends ConsumerWidget {
  const EventGuests({
    super.key,
    required this.view,
    required this.state,
    required this.actions,
    this.importGuests,
    this.onAdd,
    this.groups = const [],
    this.onGuest,
    this.onBulk,
    this.onCheckIn,
    this.busy = false,
    this.showDoor = true,
    this.canShare = true,
  });
  final EventView view;
  final EventState state;
  final EventController actions;

  /// Live import: receives "name, contact, seats" lines and the group to
  /// put them all in; returns success.
  final Future<bool> Function(String lines, String? group)? importGuests;

  /// Opens the Add a guest form; hidden without it.
  final VoidCallback? onAdd;

  /// The event's guest groups, offered when importing.
  final List<String> groups;

  /// Runs a bulk action on picked guests; without it there's no selection.
  final EventBulkAction? onBulk;

  /// Opens a guest's RSVP sheet from the guest list.
  final ValueChanged<WorkspaceRecord>? onGuest;
  final Future<bool> Function(WorkspaceRecord)? onCheckIn;
  final bool busy;

  /// Door mode and the RSVP link can be hidden until they're connected.
  final bool showDoor, canShare;

  Future<void> _import(BuildContext c, WidgetRef ref) async {
    final result = await designSheet<GuestImport>(
      c,
      title: c.tr('event.live.import_title'),
      builder: (_) => GuestImportForm(groups: groups),
    );
    if (result == null || !c.mounted) return;
    final guests = result.guests;
    if (importGuests case final import?) {
      final ok = await import(result.text, result.group);
      if (c.mounted && !ok) designToast(c, c.tr('workspaces.try_again'));
      return;
    }
    await saveWorkspaceChange(
      c,
      () => ref
          .read(localWorkspacesProvider.notifier)
          .importGuests(view.space.id, guests),
    );
  }

  @override
  Widget build(BuildContext c, WidgetRef ref) {
    final door = showDoor && state.door;
    // Door check-in lists attending guests and only searches; the guest
    // list filters by reply, group and search.
    final filters = door ? state.copyWith(group: () => null) : state;
    final list = view.guests
        .where(
          (g) => door
              ? g.status == WorkspaceStatus.confirmed
              : state.filter == null || g.status == state.filter,
        )
        .where(filters.shows)
        .toList();
    final selecting = !door && onBulk != null;
    // The event's groups and any a guest already has, as the web lists them.
    final allGroups = {
      ...groups,
      for (final g in view.guests)
        if (g.group.isNotEmpty) g.group,
    }.toList();
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 110),
      children: [
        if (showDoor) ...[
          KitSegment<bool>(
            values: const [false, true],
            selected: door,
            label: (d) => c.tr(d ? 'event.door' : 'event.guest_list'),
            onChanged: actions.door,
          ),
          const SizedBox(height: 12),
        ],
        if (!door) ...[
          // Add one guest or import a list, as the web's toolbar offers.
          Row(
            spacing: 8,
            children: [
              if (onAdd case final add?)
                Expanded(
                  child: DesignButton(
                    c.tr('event.live.guest_add'),
                    icon: TmsIcons.personAdd,
                    onPressed: busy ? null : add,
                  ),
                ),
              Expanded(
                child: DesignButton(
                  c.tr('event.import'),
                  icon: TmsIcons.importList,
                  secondary: true,
                  onPressed: busy ? null : () => _import(c, ref),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
        ],
        TmsSearchField(
          hint: c.tr('event.live.guest_search'),
          clearLabel: c.tr('event.live.clear_search'),
          initialValue: state.query,
          onChanged: actions.search,
        ),
        // Reply and group filters belong to the guest list, not the door.
        if (!door) ...[
          const SizedBox(height: 12),
          TmsChipRow(
            padding: 0,
            children: [
              if (view.live)
                EventGroupFilter(
                  groups: allGroups,
                  selected: state.group,
                  onChanged: actions.groupFilter,
                ),
              for (final s in [null, ...rsvpOrder])
                TmsChip(
                  label: s == null
                      ? c.tr('common.all')
                      : c.tr('event.rsvp.${s.name}'),
                  color: s == null ? null : rsvpTone(c, s),
                  dot: s != null,
                  count: s == null ? view.guests.length : view.count(s),
                  selected: state.filter == s,
                  onTap: () => actions.filter(s),
                ),
            ],
          ),
        ],
        if (selecting && state.selected.isNotEmpty) ...[
          const SizedBox(height: 12),
          EventSelectionBar(
            view: view,
            state: state,
            actions: actions,
            shown: list,
            groups: allGroups,
            onBulk: onBulk!,
            busy: busy,
          ),
        ],
        if (door) ...[
          const SizedBox(height: 12),
          KitCard(
            color: c.dark ? const Color(0xff2a2846) : null,
            child: Row(
              spacing: 12,
              children: [
                Text(
                  '${view.checkedIn}',
                  style: const TextStyle(
                    fontSize: 30,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Expanded(
                  child: Text(
                    c.tr(
                      'event.checked_in_of',
                      namedArgs: {'n': '${view.seatsConfirmed}'},
                    ),
                    style: const TextStyle(fontSize: 13.5),
                  ),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 12),
        if (view.guests.isEmpty)
          const SpecialEmpty('guests')
        else if (list.isEmpty)
          KitCard(child: DesignLabel(c.tr('event.live.no_match')))
        else
          KitList(
            children: [
              for (final g in list)
                EventGuestRow(
                  key: ValueKey(g.id),
                  guest: g,
                  door: door,
                  selected: state.selected.contains(g.id),
                  onSelect: selecting && !busy
                      ? () => actions.toggleGuest(g.id)
                      : null,
                  table: view.live ? view.tableName(g) : null,
                  onTap: busy
                      ? null
                      : selecting && state.selected.isNotEmpty
                      ? () => actions.toggleGuest(g.id)
                      : !door
                      ? (onGuest == null ? null : () => onGuest!(g))
                      : () async {
                          final table = view.live ? view.tableName(g) : g.group;
                          final arrived = c.tr(
                            'event.checked_in',
                            namedArgs: {
                              'name': g.title,
                              'table': table == null || table.isEmpty
                                  ? c.tr('event.no_table')
                                  : table,
                            },
                          );
                          final ok =
                              await (onCheckIn?.call(g) ??
                                  actions.toggleCheckIn(g));
                          if (ok && !g.checkedIn && c.mounted) {
                            designToast(c, arrived);
                          }
                        },
                ),
            ],
          ),
        if (canShare) ...[
          const SizedBox(height: 12),
          DesignButton(
            c.tr('event.share_rsvp'),
            onPressed: () => showGuestPage(c, view.space.id),
          ),
        ],
      ],
    );
  }
}
