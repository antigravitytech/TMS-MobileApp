part of '../approvals_screen.dart';

/// Waiting, average review time, approved and returned this week.
class _ReviewStats extends StatelessWidget {
  const _ReviewStats({required this.review});
  final ReviewQueue review;

  @override
  Widget build(BuildContext context) => DesignCard(
    padding: const EdgeInsets.all(11),
    child: Row(
      children: [
        for (final (label, value, color) in [
          (
            context.tr('approvals.waiting'),
            '${review.tasks.length}',
            context.foreground,
          ),
          (
            context.tr('approvals.avg_review'),
            context.tr(
              'approvals.hours',
              namedArgs: {
                'n': NumberFormat.decimalPattern(
                  context.locale.toString(),
                ).format(double.parse(review.avgHours.toStringAsFixed(1))),
              },
            ),
            context.foreground,
          ),
          (
            context.tr('approvals.approved'),
            '${review.approved}',
            DesignColor.green,
          ),
          (
            context.tr('common.returned'),
            '${review.returned}',
            const Color(0xfff59562),
          ),
        ])
          Expanded(
            child: Column(
              spacing: 5,
              children: [
                Text(
                  value,
                  style: TextStyle(
                    fontSize: 22,
                    color: color,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  label,
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 11, color: context.muted),
                ),
              ],
            ),
          ),
      ],
    ),
  );
}
