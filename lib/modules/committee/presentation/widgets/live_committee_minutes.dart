import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../shared/design/design_tokens.dart';
import '../../../../shared/design/design_widgets.dart';
import '../../../../shared/design/tms_icons.dart';
import '../../../../shared/kit/kit_visuals.dart';
import '../../../specials/presentation/widgets/special_widgets.dart';
import '../../../workspace/domain/local_workspace.dart';
import '../../application/committee_board.dart';
import '../../../../shared/widgets/tms_icon_action.dart';

/// Posted minutes, newest first, with who has read them. Minutes that give
/// someone a job ("Chinwe to get quotes") offer to turn those lines into
/// action items. Take minutes sits below the list.
class LiveCommitteeMinutes extends StatelessWidget {
  const LiveCommitteeMinutes({
    super.key,
    required this.minutes,
    required this.today,
    required this.onAdd,
    required this.onActions,
    required this.onRemove,
  });

  final List<WorkspaceRecord> minutes;
  final DateTime today;

  /// Each is null while a save runs.
  final VoidCallback? onAdd;
  final ValueChanged<WorkspaceRecord>? onActions;
  final ValueChanged<WorkspaceRecord>? onRemove;

  @override
  Widget build(BuildContext context) => ListView(
    physics: const AlwaysScrollableScrollPhysics(),
    padding: const EdgeInsets.fromLTRB(20, 14, 20, DesignSpace.fabClearance),
    children: [
      specialIntro(context, 'committee.minutes_intro'),
      if (minutes.isEmpty)
        const Padding(
          padding: EdgeInsets.only(bottom: 10),
          child: SpecialEmpty('minutes'),
        ),
      for (final (i, entry) in minutes.indexed)
        Padding(
          key: ValueKey(entry.id),
          padding: const EdgeInsets.only(bottom: 10),
          child: DesignEntrance(
            order: i,
            child: _MinutesCard(
              minutes: entry,
              today: today,
              onActions: onActions,
              onRemove: onRemove,
            ),
          ),
        ),
      const SizedBox(height: 2),
      DesignButton(
        context.tr('workspace_quick_add.take_minutes'),
        icon: TmsIcons.add,
        secondary: true,
        onPressed: onAdd,
      ),
    ],
  );
}

class _MinutesCard extends StatefulWidget {
  const _MinutesCard({
    required this.minutes,
    required this.today,
    required this.onActions,
    required this.onRemove,
  });

  final WorkspaceRecord minutes;
  final DateTime today;
  final ValueChanged<WorkspaceRecord>? onActions;
  final ValueChanged<WorkspaceRecord>? onRemove;

  @override
  State<_MinutesCard> createState() => _MinutesCardState();
}

class _MinutesCardState extends State<_MinutesCard> {
  static const _collapsedLines = 6;
  var _open = false;

  @override
  Widget build(BuildContext c) {
    final entry = widget.minutes;
    final text = entry.notes.isNotEmpty ? entry.notes : entry.title;
    final long =
        '\n'.allMatches(text).length >= _collapsedLines || text.length > 320;
    final jobs = committeeJobs(text).length;
    final read = int.tryParse(entry.fields['read'] ?? '');
    final total = int.tryParse(entry.fields['of'] ?? '');
    final number = NumberFormat.decimalPattern(c.locale.toString());
    return KitCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            spacing: 10,
            children: [
              const KitTile(TmsIcons.file, color: DesignColor.blue, size: 34),
              Expanded(
                child: Text(switch (entry.date) {
                  final date? => specialWhen(c, date.toLocal(), widget.today),
                  null => c.tr('committee.tabs.minutes'),
                }, style: TextStyle(fontSize: 12, color: c.muted)),
              ),
              if (widget.onRemove case final remove?)
                TmsIconAction(
                  icon: TmsIcons.delete,
                  tooltip: c.tr('workspaces.remove'),
                  onTap: () => remove(entry),
                ),
            ],
          ),
          const SizedBox(height: 10),
          AnimatedSize(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: Text(
              text,
              maxLines: _open || !long ? null : _collapsedLines,
              overflow: _open || !long ? null : TextOverflow.fade,
              style: const TextStyle(fontSize: 13.5, height: 1.5),
            ),
          ),
          if (long)
            TextButton(
              style: TextButton.styleFrom(
                padding: EdgeInsets.zero,
                visualDensity: VisualDensity.compact,
              ),
              onPressed: () => setState(() => _open = !_open),
              child: Text(
                c.tr(
                  _open ? 'committee.minutes_less' : 'committee.minutes_more',
                ),
              ),
            ),
          if (read != null) ...[
            const SizedBox(height: 12),
            Row(
              spacing: 10,
              children: [
                if (total != null && total > 0 && read <= total)
                  Expanded(
                    child: KitBar(
                      value: read / total,
                      color: const Color(0xff2bb3a3),
                    ),
                  ),
                Text(
                  total != null && read <= total
                      ? c.tr(
                          'specials.read_by',
                          namedArgs: {
                            'n': number.format(read),
                            'total': number.format(total),
                          },
                        )
                      : c.plural(
                          'committee.live.minutes_read',
                          read,
                          namedArgs: {'n': number.format(read)},
                        ),
                  style: TextStyle(fontSize: 12, color: c.muted),
                ),
              ],
            ),
          ],
          if (jobs > 0) ...[
            const SizedBox(height: DesignSpace.item),
            DesignButton(
              c.plural('committee.to_actions_count', jobs),
              icon: TmsIcons.checkSquare,
              secondary: true,
              onPressed: switch (widget.onActions) {
                final onActions? => () => onActions(entry),
                null => null,
              },
            ),
          ],
        ],
      ),
    );
  }
}
