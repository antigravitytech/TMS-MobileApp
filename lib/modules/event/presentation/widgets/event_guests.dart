import 'package:easy_localization/easy_localization.dart';
import '../../../../shared/widgets/tms_chip.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/design/design_tokens.dart';
import '../../../../shared/design/design_widgets.dart';
import '../../../specials/presentation/widgets/special_widgets.dart';
import '../../../workspace/application/local_workspaces.dart';
import '../../../workspace/domain/local_workspace.dart';
import '../../../workspace/domain/workspace_kind.dart';
import '../../../../shared/kit/kit_controls.dart';
import '../../../../shared/kit/kit.dart';
import '../../../../shared/kit/kit_visuals.dart';
import 'event_guest_import.dart';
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
    this.onGuest,
    this.onCheckIn,
    this.busy = false,
    this.showDoor = true,
    this.canShare = true,
  });
  final EventView view;
  final EventState state;
  final EventController actions;

  /// Live import: receives "name, contact, seats" lines; returns success.
  final Future<bool> Function(String lines)? importGuests;

  /// Opens a guest's RSVP sheet from the guest list.
  final ValueChanged<WorkspaceRecord>? onGuest;
  final Future<bool> Function(WorkspaceRecord)? onCheckIn;
  final bool busy;

  /// Door mode and the RSVP link can be hidden until they're connected.
  final bool showDoor, canShare;

  Future<void> _import(BuildContext c, WidgetRef ref) async {
    final guests = await designSheet<List<WorkspaceRecord>>(
      c,
      title: c.tr('workspaces.import_guests'),
      builder: (_) => const GuestImportForm(),
    );
    if (guests == null || !c.mounted) return;
    if (importGuests case final import?) {
      final ok = await import(
        guests
            .map(
              (g) => [
                g.title,
                g.fields['phone'] ?? g.fields['email'] ?? '',
                '${g.duration < 1 ? 1 : g.duration}',
              ].join(', '),
            )
            .join('\n'),
      );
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
    final list = view.guests
        .where((g) => state.filter == null || g.status == state.filter)
        .where((g) => !door || g.status == WorkspaceStatus.confirmed)
        .toList();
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
        SizedBox(
          height: 42,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: [
              for (final s in [
                null,
                ...rsvpOrder.where((s) => s != WorkspaceStatus.notInvited),
              ])
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: Center(
                    child: TmsChip(
                      label: s == null
                          ? c.tr('common.all')
                          : c.tr('event.rsvp.${s.name}'),
                      count: s == null ? view.guests.length : view.count(s),
                      selected: state.filter == s,
                      onTap: () => actions.filter(s),
                    ),
                  ),
                ),
            ],
          ),
        ),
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
        if (list.isEmpty)
          const SpecialEmpty('guests')
        else
          KitList(
            children: [
              for (final g in list)
                _GuestRow(
                  key: ValueKey(g.id),
                  guest: g,
                  door: door,
                  table: view.live ? view.tableName(g) : null,
                  onTap: busy
                      ? null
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
        const SizedBox(height: 12),
        Row(
          spacing: 8,
          children: [
            Expanded(
              child: DesignButton(
                c.tr('event.import'),
                secondary: true,
                onPressed: busy ? null : () => _import(c, ref),
              ),
            ),
            if (canShare)
              Expanded(
                child: DesignButton(
                  c.tr('event.share_rsvp'),
                  onPressed: () => showGuestPage(c, view.space.id),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

/// `.gst` row: avatar, name ×party, side · meal · table and the reply.
class _GuestRow extends StatelessWidget {
  const _GuestRow({
    super.key,
    required this.guest,
    required this.door,
    required this.onTap,
    this.table,
  });
  final WorkspaceRecord guest;
  final bool door;
  final VoidCallback? onTap;
  final String? table;
  @override
  Widget build(BuildContext c) {
    final g = guest;
    final (initials, color) = kitPerson(g.title);
    final meta = [
      g.fields['side'] ?? '',
      g.fields['meal'] ?? '',
      g.group,
      table ?? '',
    ].where((s) => s.isNotEmpty).join(' · ');
    final (label, tone) = door
        ? (
            c.tr(g.checkedIn ? 'event.status_in' : 'event.status_expected'),
            g.checkedIn ? KitColor.done : c.muted,
          )
        : (c.tr('event.rsvp.${g.status.name}'), rsvpTone(c, g.status));
    return InkWell(
      onTap: onTap,
      child: AnimatedContainer(
        duration: DesignMotion.fast,
        color: door && g.checkedIn
            ? KitColor.done.withValues(alpha: .1)
            : Colors.transparent,
        constraints: const BoxConstraints(minHeight: 64),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          spacing: 12,
          children: [
            DesignAvatar(initials, size: 36, color: color),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text.rich(
                    TextSpan(
                      text: g.title,
                      children: [
                        TextSpan(
                          text: ' ×${EventView.guestsInParty(g)}',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                            color: c.muted,
                          ),
                        ),
                      ],
                    ),
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (meta.isNotEmpty)
                    Text(meta, style: TextStyle(fontSize: 12, color: c.muted)),
                ],
              ),
            ),
            KitPop(key: ValueKey(label), child: KitStatus(label, tone)),
          ],
        ),
      ),
    );
  }
}
