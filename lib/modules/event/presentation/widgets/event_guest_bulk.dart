import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../shared/design/design_widgets.dart';
import '../../../../shared/design/tms_icons.dart';
import '../../../../shared/kit/kit_visuals.dart';
import '../../../../shared/widgets/tms_chip.dart';
import '../../../../shared/widgets/tms_confirm_dialog.dart';
import '../../../../shared/widgets/tms_option_sheet.dart';
import '../../../workspace/domain/local_workspace.dart';
import '../../../workspace/domain/workspace_kind.dart';
import '../../application/event_controller.dart';

/// Runs a `guest-action` on the picked guests; returns success.
typedef EventBulkAction =
    Future<bool> Function(
      List<WorkspaceRecord> guests,
      String action,
      Map<String, Object?> extra,
    );

/// RSVP statuses and the values the API takes for them.
const _rsvpValues = {
  WorkspaceStatus.confirmed: 'attending',
  WorkspaceStatus.maybe: 'maybe',
  WorkspaceStatus.pending: 'invited',
  WorkspaceStatus.notInvited: 'not_sent',
  WorkspaceStatus.declined: 'declined',
};

/// The group filter as a chip: "Group: All", a group or "No group".
class EventGroupFilter extends StatelessWidget {
  const EventGroupFilter({
    super.key,
    required this.groups,
    required this.selected,
    required this.onChanged,
  });

  final List<String> groups;

  /// Null for every group, '' for guests without one.
  final String? selected;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext c) {
    String label(String? group) => switch (group) {
      null => c.tr('common.all'),
      '' => c.tr('event.live.no_group'),
      final group => group,
    };
    return TmsChip(
      label: c.tr(
        'event.live.group_filter',
        namedArgs: {'group': label(selected)},
      ),
      selected: selected != null,
      trailingIcon: TmsIcons.chevronDown,
      onTap: () async {
        // A sentinel, as the sheet returns null when dismissed.
        const all = '\u0000';
        final picked = await showTmsOptionSheet<String>(
          c,
          title: c.tr('event.live.guest_group'),
          selected: selected ?? all,
          options: [
            (value: all, label: c.tr('common.all')),
            for (final group in groups) (value: group, label: group),
            (value: '', label: c.tr('event.live.no_group')),
          ],
        );
        if (picked != null) onChanged(picked == all ? null : picked);
      },
    );
  }
}

/// "N selected" with Send invites, Mark as (RSVP, group, table or
/// remove), select all and clear, as the web's selection bar.
class EventSelectionBar extends StatelessWidget {
  const EventSelectionBar({
    super.key,
    required this.view,
    required this.state,
    required this.actions,
    required this.shown,
    required this.groups,
    required this.onBulk,
    this.busy = false,
  });

  final EventView view;
  final EventState state;
  final EventController actions;

  /// The guests the filters show, for Select all.
  final List<WorkspaceRecord> shown;
  final List<String> groups;
  final EventBulkAction onBulk;
  final bool busy;

  List<WorkspaceRecord> get _picked =>
      view.guests.where((g) => state.selected.contains(g.id)).toList();

  Future<void> _run(
    BuildContext c,
    String action,
    Map<String, Object?> extra,
    String done,
  ) async {
    final picked = _picked;
    if (await onBulk(picked, action, extra)) {
      actions.clearSelection();
      if (c.mounted) {
        designToast(c, c.plural(done, picked.length, name: 'count'));
      }
    }
  }

  Future<void> _markAs(BuildContext c) async {
    final choice = await showTmsOptionSheet<String>(
      c,
      title: c.tr('event.live.mark_as'),
      selected: '',
      options: [
        for (final MapEntry(key: status, value: rsvp) in _rsvpValues.entries)
          (value: rsvp, label: c.tr('event.rsvp.${status.name}')),
        (value: '#group', label: c.tr('event.live.move_group')),
        if (view.tables.isNotEmpty)
          (value: '#table', label: c.tr('event.live.seat_at')),
        (value: '#delete', label: c.tr('event.live.remove_guests')),
      ],
    );
    if (choice == null || !c.mounted) return;
    switch (choice) {
      case '#group':
        final group = await showTmsOptionSheet<String>(
          c,
          title: c.tr('event.live.move_group'),
          selected: '\u0000',
          options: [
            for (final group in groups) (value: group, label: group),
            (value: '', label: c.tr('event.live.no_group')),
          ],
        );
        if (group != null && c.mounted) {
          await _run(c, 'set_group', {
            'group': group.isEmpty ? null : group,
          }, 'event.live.guests_updated');
        }
      case '#table':
        final table = await showTmsOptionSheet<String>(
          c,
          title: c.tr('event.live.seat_at'),
          selected: '\u0000',
          options: [
            for (final t in view.tables) (value: t.id, label: t.title),
            (value: '', label: c.tr('event.no_table')),
          ],
        );
        if (table != null && c.mounted) {
          await _run(c, 'set_table', {
            'table_id': table.isEmpty ? null : table,
          }, 'event.live.guests_updated');
        }
      case '#delete':
        final ok = await showTmsConfirmDialog(
          c,
          title: c.plural(
            'event.live.remove_guests_confirm',
            state.selected.length,
            name: 'count',
          ),
          message: c.tr('event.live.remove_guests_body'),
          confirmLabel: c.tr('workspaces.remove'),
          icon: TmsIcons.delete,
          destructive: true,
        );
        if (ok && c.mounted) {
          await _run(c, 'delete', const {}, 'event.live.guests_removed');
        }
      default:
        await _run(c, 'set_rsvp', {
          'rsvp': choice,
        }, 'event.live.guests_updated');
    }
  }

  @override
  Widget build(BuildContext c) {
    final count = state.selected.length;
    final allShown =
        shown.isNotEmpty && shown.every((g) => state.selected.contains(g.id));
    return KitCard(
      padding: const EdgeInsets.fromLTRB(14, 8, 4, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  c.plural('event.live.selected', count, name: 'count'),
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
              if (!allShown)
                TextButton(
                  onPressed: () => actions.selectAll(shown.map((g) => g.id)),
                  child: Text(c.tr('event.live.select_all')),
                ),
              IconButton(
                tooltip: c.tr('event.live.clear_selection'),
                icon: const Icon(TmsIcons.close, size: 18),
                onPressed: actions.clearSelection,
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.only(right: 10, bottom: 4),
            child: Row(
              spacing: 8,
              children: [
                Expanded(
                  child: DesignButton(
                    c.tr('event.live.send_invites'),
                    icon: TmsIcons.send,
                    busy: busy,
                    onPressed: () =>
                        _run(c, 'invite', const {}, 'event.live.invites_sent'),
                  ),
                ),
                Expanded(
                  child: DesignButton(
                    c.tr('event.live.mark_as'),
                    icon: TmsIcons.more,
                    secondary: true,
                    onPressed: busy ? null : () => _markAs(c),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
