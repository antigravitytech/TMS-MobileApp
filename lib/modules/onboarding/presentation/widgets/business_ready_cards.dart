part of '../business_ready_screen.dart';

class _ReadyList extends StatelessWidget {
  const _ReadyList({required this.rows});

  final List<(IconData, Color, String)> rows;

  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(
      color: context.panel,
      border: Border.all(color: context.outline),
      borderRadius: BorderRadius.circular(22),
    ),
    child: Column(
      children: [
        for (final (index, (icon, accent, title)) in rows.indexed) ...[
          if (index > 0)
            Divider(height: 1, color: context.outline.withValues(alpha: .08)),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 14),
            child: Row(
              spacing: 12,
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: .13),
                    border: Border.all(color: accent.withValues(alpha: .28)),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(icon, size: 20, color: accent),
                ),
                Expanded(
                  child: Text(
                    title,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    ),
  );
}

/// The approval notice: the dashboard opens once the workspace is approved.
class _AwaitingApproval extends StatelessWidget {
  const _AwaitingApproval({required this.workspace});
  final String workspace;

  @override
  Widget build(BuildContext context) => DesignCard(
    child: Row(
      spacing: 12,
      children: [
        const Icon(TmsIcons.clock, size: 20),
        Expanded(
          child: Text(
            context.tr(
              'home.pending_approval',
              namedArgs: {'workspace': workspace},
            ),
          ),
        ),
      ],
    ),
  );
}
