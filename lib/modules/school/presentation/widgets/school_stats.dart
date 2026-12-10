import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../shared/design/design_tokens.dart';
import '../../../../shared/design/tms_icons.dart';
import '../../../../shared/widgets/tms_stat_grid.dart';

/// The School summary: assignments open, waiting for your check, overdue
/// and this week.
class SchoolStats extends StatelessWidget {
  const SchoolStats({
    super.key,
    required this.open,
    required this.waiting,
    required this.overdue,
    required this.thisWeek,
  });
  final int open, waiting, overdue, thisWeek;

  @override
  Widget build(BuildContext context) => TmsStatGrid(
    stats: [
      (
        count: open,
        label: context.tr('school.assignments'),
        icon: TmsIcons.book,
        color: context.lavender,
      ),
      (
        count: waiting,
        label: context.tr('school.waiting'),
        icon: TmsIcons.visibility,
        color: DesignColor.purple,
      ),
      (
        count: overdue,
        label: context.tr('school.overdue'),
        icon: TmsIcons.warning,
        color: DesignColor.red,
      ),
      (
        count: thisWeek,
        label: context.tr('school.this_week'),
        icon: TmsIcons.calendar,
        color: DesignColor.amber,
      ),
    ],
  );
}
