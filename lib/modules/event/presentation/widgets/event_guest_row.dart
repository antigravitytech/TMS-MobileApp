import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../shared/design/design_tokens.dart';
import '../../../../shared/design/design_widgets.dart';
import '../../../../shared/design/tms_icons.dart';
import '../../../../shared/kit/kit.dart';
import '../../../../shared/kit/kit_visuals.dart';
import '../../../workspace/domain/local_workspace.dart';
import '../../application/event_controller.dart';
import 'event_guests.dart' show rsvpTone;

/// `.gst` row: avatar, name ×party, side · meal · table and the reply.
class EventGuestRow extends StatelessWidget {
  const EventGuestRow({
    super.key,
    required this.guest,
    required this.door,
    required this.onTap,
    this.table,
    this.selected = false,
    this.onSelect,
  });
  final WorkspaceRecord guest;
  final bool door;
  final VoidCallback? onTap;
  final String? table;

  /// Picked for a bulk action; [onSelect] shows the checkbox.
  final bool selected;
  final VoidCallback? onSelect;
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
      onLongPress: onSelect,
      child: AnimatedContainer(
        duration: DesignMotion.fast,
        color: door && g.checkedIn
            ? KitColor.done.withValues(alpha: .1)
            : selected
            ? DesignColor.purple.withValues(alpha: .1)
            : Colors.transparent,
        constraints: const BoxConstraints(minHeight: 64),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          spacing: 12,
          children: [
            if (onSelect case final select?)
              SizedBox.square(
                dimension: 24,
                child: Checkbox(
                  value: selected,
                  onChanged: (_) => select(),
                  semanticLabel: c.tr(
                    'event.live.select_guest',
                    namedArgs: {'name': g.title},
                  ),
                ),
              ),
            DesignAvatar(initials, size: 36, color: color),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text.rich(
                    TextSpan(
                      text: g.title,
                      children: [
                        if (g.fields['vip'] == 'true')
                          const WidgetSpan(
                            alignment: PlaceholderAlignment.middle,
                            child: Padding(
                              padding: EdgeInsets.only(left: 4),
                              child: Icon(
                                TmsIcons.starFilled,
                                size: 14,
                                color: DesignColor.amber,
                              ),
                            ),
                          ),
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
