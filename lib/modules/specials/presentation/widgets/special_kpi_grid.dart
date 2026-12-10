import 'package:material_ui/material_ui.dart';

import '../../../individual/presentation/widgets/individual_home_widgets.dart';

typedef SpecialKpi = (
  String value,
  String label,
  IconData icon,
  Color? color,
  VoidCallback onTap,
);

/// Two-column grid of `.kpi` cards with equal heights per row.
class SpecialKpiGrid extends StatelessWidget {
  const SpecialKpiGrid(this.cards, {super.key, this.fullWidthLast = false});
  final List<SpecialKpi> cards;
  final bool fullWidthLast;
  @override
  Widget build(BuildContext c) => Column(
    spacing: 10,
    children: [
      for (var i = 0; i < cards.length; i += 2)
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 10,
            children: [
              for (final (value, label, icon, color, onTap)
                  in cards.skip(i).take(2))
                Expanded(
                  child: IndividualKpi(
                    icon: icon,
                    color: color,
                    value: value,
                    label: label,
                    onTap: onTap,
                  ),
                ),
              if (!fullWidthLast && i + 1 >= cards.length)
                const Expanded(child: SizedBox()),
            ],
          ),
        ),
    ],
  );
}
