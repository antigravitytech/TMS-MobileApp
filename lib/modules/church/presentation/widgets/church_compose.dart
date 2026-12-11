import 'package:material_ui/material_ui.dart';

import '../../../../shared/kit/kit.dart';

/// `.urgent` banner on a unit card.
class ChurchUrgent extends StatelessWidget {
  const ChurchUrgent(this.text, {super.key});
  final String text;
  @override
  Widget build(BuildContext c) => Container(
    width: double.infinity,
    margin: const EdgeInsets.only(top: 10),
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
    decoration: BoxDecoration(
      color: KitColor.overdue.withValues(alpha: .12),
      borderRadius: BorderRadius.circular(10),
    ),
    child: Text(
      text,
      style: const TextStyle(
        fontSize: 12.5,
        fontWeight: FontWeight.w600,
        color: KitColor.overdue,
      ),
    ),
  );
}
