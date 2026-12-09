import 'package:material_ui/material_ui.dart';

import '../../../../shared/design/design_tokens.dart';
import '../../../../shared/kit/kit_visuals.dart';

class LiveFamilyHomeRow extends StatelessWidget {
  const LiveFamilyHomeRow({
    super.key,
    required this.icon,
    required this.color,
    required this.title,
    this.details = '',
    this.actions = const [],
  });

  final IconData icon;
  final Color color;
  final String title, details;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      border: Border(bottom: BorderSide(color: context.outline)),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 12,
      children: [
        KitTile(icon, color: color),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 5,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
              if (details.isNotEmpty)
                Text(
                  details,
                  style: TextStyle(fontSize: 12, color: context.muted),
                ),
              if (actions.isNotEmpty)
                Wrap(spacing: 8, runSpacing: 4, children: actions),
            ],
          ),
        ),
      ],
    ),
  );
}
