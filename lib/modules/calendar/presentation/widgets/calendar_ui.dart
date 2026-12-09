import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../shared/design/design_tokens.dart';
import '../../../../shared/design/tms_icons.dart';
import '../../domain/calendar_item.dart';

extension CalendarKindUi on CalendarKind {
  Color get color => switch (this) {
    CalendarKind.meeting => DesignColor.purple,
    CalendarKind.reminder => DesignColor.amber,
    CalendarKind.task => DesignColor.blue,
    CalendarKind.review => DesignColor.red,
    CalendarKind.routine => DesignColor.teal,
    CalendarKind.birthday => DesignColor.rose,
    CalendarKind.plan => DesignColor.teal,
    CalendarKind.project => DesignColor.blue,
    CalendarKind.milestone => DesignColor.purple,
    CalendarKind.clock => DesignColor.green,
    CalendarKind.holiday => DesignColor.amber,
  };

  IconData get icon => switch (this) {
    CalendarKind.meeting => TmsIcons.groups,
    CalendarKind.reminder => TmsIcons.alarm,
    CalendarKind.task => TmsIcons.checkSquare,
    CalendarKind.review => TmsIcons.verified,
    CalendarKind.routine => TmsIcons.repeat,
    CalendarKind.birthday => TmsIcons.birthday,
    CalendarKind.plan => TmsIcons.calendar,
    CalendarKind.project => TmsIcons.flag,
    CalendarKind.milestone => TmsIcons.flag,
    CalendarKind.clock => TmsIcons.clock,
    CalendarKind.holiday => TmsIcons.celebration,
  };

  /// The filter chip's plural label.
  String plural(BuildContext context) => context.tr('calendar.kinds.$name');

  /// The single row's label.
  String single(BuildContext context) => context.tr('calendar.kind.$name');
}

String calendarTime(BuildContext context, DateTime at) =>
    DateFormat.jm(context.locale.toString()).format(at);

String calendarRange(BuildContext context, DateTime from, DateTime to) =>
    context.tr(
      'calendar.time_range',
      namedArgs: {
        'from': calendarTime(context, from),
        'to': calendarTime(context, to),
      },
    );

/// "Today", or a day such as "Wednesday, 2 December".
String calendarDay(BuildContext context, DateTime day) =>
    DateUtils.isSameDay(day, DateTime.now())
    ? context.tr('calendar.today')
    : DateFormat('EEEE, d MMMM', context.locale.toString()).format(day);

/// "Wed, 2 Dec · 2:00 PM – 3:00 PM".
String calendarWhen(BuildContext context, DateTime from, DateTime to) =>
    '${DateFormat('EEE, d MMM', context.locale.toString()).format(from)}'
    ' · ${calendarRange(context, from, to)}';

/// A small tinted square holding a kind's icon.
class CalendarKindBadge extends StatelessWidget {
  const CalendarKindBadge(this.kind, {super.key, this.size = 40, this.icon});
  final CalendarKind kind;
  final double size;

  /// Overrides the kind's icon, such as a workspace section's.
  final IconData? icon;
  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      color: kind.color.withValues(alpha: .18),
      borderRadius: BorderRadius.circular(size * .32),
    ),
    child: Icon(icon ?? kind.icon, size: size * .48, color: kind.color),
  );
}

/// One labelled fact in a details sheet.
class CalendarFact extends StatelessWidget {
  const CalendarFact(this.icon, this.label, this.value, {super.key});
  final IconData icon;
  final String label, value;
  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: 12,
    children: [
      Padding(
        padding: const EdgeInsets.only(top: 2),
        child: Icon(icon, size: 18, color: context.muted),
      ),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 2,
          children: [
            Text(label, style: TextStyle(fontSize: 12, color: context.muted)),
            Text(
              value,
              style: const TextStyle(
                fontSize: 14.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    ],
  );
}
