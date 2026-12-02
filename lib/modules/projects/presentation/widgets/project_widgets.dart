part of '../projects_screen.dart';

class _Metric extends StatelessWidget {
  const _Metric(this.label, this.value, this.color);
  final String label;
  final int value;
  final Color color;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: 6,
    children: [
      Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(color: context.muted, fontSize: 12),
            ),
          ),
          Text(
            '$value%',
            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
          ),
        ],
      ),
      LinearProgressIndicator(
        value: value / 100,
        minHeight: 6,
        color: color,
        backgroundColor: context.raised,
        borderRadius: BorderRadius.circular(8),
      ),
    ],
  );
}

class _ProjectFilter extends StatelessWidget {
  const _ProjectFilter({
    required this.label,
    required this.count,
    required this.color,
    required this.selected,
    required this.onTap,
  });
  final String label;
  final int count;
  final Color color;
  final bool selected;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => TmsChip(
    label: label,
    selected: selected,
    onTap: onTap,
    color: color,
    dot: true,
    count: count,
  );
}
