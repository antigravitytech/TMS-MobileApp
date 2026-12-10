import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';

import '../design/design_tokens.dart';

/// One number on a [TmsStatGrid]: its count, translated label, icon and
/// the colour it takes when there is something to count.
typedef TmsStat = ({int count, String label, IconData icon, Color color});

/// Summary numbers as a grid of two-column tiles: a tinted icon, the count
/// and its label. A tile takes its colour only when its count is above
/// zero, so an empty week reads calm rather than alarming.
class TmsStatGrid extends StatelessWidget {
  const TmsStatGrid({super.key, required this.stats});
  final List<TmsStat> stats;

  @override
  Widget build(BuildContext context) => Column(
    spacing: 10,
    children: [
      for (var from = 0; from < stats.length; from += 2)
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 10,
            children: [
              for (var i = from; i < from + 2; i++)
                Expanded(
                  child: i < stats.length
                      ? _Tile(
                          count: stats[i].count,
                          label: stats[i].label,
                          icon: stats[i].icon,
                          color: stats[i].color,
                        )
                      : const SizedBox(),
                ),
            ],
          ),
        ),
    ],
  );
}

class _Tile extends StatelessWidget {
  const _Tile({
    required this.count,
    required this.label,
    required this.icon,
    required this.color,
  });
  final int count;
  final String label;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final tint = count > 0 ? color : context.muted;
    final number = NumberFormat.decimalPattern(
      context.locale.toString(),
    ).format(count);
    return Semantics(
      label: '$label: $number',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
        decoration: BoxDecoration(
          color: count > 0 ? color.withValues(alpha: .07) : context.panel,
          border: Border.all(
            color: count > 0 ? color.withValues(alpha: .28) : context.outline,
          ),
          borderRadius: BorderRadius.circular(18),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 10,
          children: [
            Row(
              children: [
                Container(
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    color: tint.withValues(alpha: .14),
                    borderRadius: BorderRadius.circular(9),
                  ),
                  child: Icon(icon, size: 16, color: tint),
                ),
                const Spacer(),
                Text(
                  number,
                  style: TextStyle(
                    fontSize: 24,
                    height: 1,
                    fontWeight: FontWeight.w700,
                    color: count > 0 ? context.foreground : context.muted,
                  ),
                ),
              ],
            ),
            Text(
              label,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12.5,
                height: 1.3,
                fontWeight: FontWeight.w500,
                color: context.muted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
