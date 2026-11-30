part of '../calendar_screen.dart';

/// Kind dots for one day: one per kind, at most three.
List<CalendarKind> _kindsOn(List<CalendarItem> items, DateTime day) => [
  for (final kind in CalendarKind.values)
    if (items.any((i) => i.kind == kind && i.on(day))) kind,
].take(3).toList();

/// Swipes left and right step a month or a week.
class _Swipe extends StatelessWidget {
  const _Swipe({required this.onSwipe, required this.child});
  final ValueChanged<int> onSwipe;
  final Widget child;
  @override
  Widget build(BuildContext context) => GestureDetector(
    behavior: HitTestBehavior.translucent,
    onHorizontalDragEnd: (details) {
      final v = details.primaryVelocity ?? 0;
      if (v.abs() > 250) onSwipe(v < 0 ? 1 : -1);
    },
    child: child,
  );
}

class _WeekdayLabels extends StatelessWidget {
  const _WeekdayLabels();
  @override
  Widget build(BuildContext context) {
    final names = DateFormat.E(context.locale.toString());
    // 2024-01-01 was a Monday.
    return Row(
      children: [
        for (var i = 0; i < 7; i++)
          Expanded(
            child: Text(
              names.format(DateTime(2024, 1, 1 + i)).toUpperCase(),
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
                letterSpacing: .6,
                color: context.muted,
              ),
            ),
          ),
      ],
    );
  }
}

class _DayCell extends StatelessWidget {
  const _DayCell({
    required this.day,
    required this.kinds,
    required this.selected,
    required this.faded,
    required this.onTap,
    this.tall = false,
  });
  final DateTime day;
  final List<CalendarKind> kinds;
  final bool selected, faded, tall;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final today = DateUtils.isSameDay(day, DateTime.now());
    return Semantics(
      button: true,
      selected: selected,
      label: DateFormat.MMMMEEEEd(context.locale.toString()).format(day),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: SizedBox(
          height: tall ? 64 : 46,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            spacing: 4,
            children: [
              AnimatedContainer(
                duration: DesignMotion.duration(context, DesignMotion.fast),
                curve: DesignMotion.curve,
                width: 32,
                height: 32,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: selected ? DesignColor.purple : Colors.transparent,
                  border: today && !selected
                      ? Border.all(color: DesignColor.purple, width: 1.6)
                      : null,
                ),
                child: Text(
                  '${day.day}',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: selected || today
                        ? FontWeight.w800
                        : FontWeight.w500,
                    color: selected
                        ? DesignColor.ink
                        : faded
                        ? context.muted.withValues(alpha: .45)
                        : context.foreground,
                  ),
                ),
              ),
              SizedBox(
                height: 5,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  spacing: 3,
                  children: [
                    for (final kind in kinds)
                      Container(
                        width: 5,
                        height: 5,
                        decoration: BoxDecoration(
                          color: kind.color.withValues(alpha: faded ? .4 : 1),
                          shape: BoxShape.circle,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MonthGrid extends StatelessWidget {
  const _MonthGrid({
    super.key,
    required this.month,
    required this.selected,
    required this.items,
    required this.onSelect,
    required this.onSwipe,
  });
  final DateTime month, selected;
  final List<CalendarItem> items;
  final ValueChanged<DateTime> onSelect;
  final ValueChanged<int> onSwipe;
  @override
  Widget build(BuildContext context) {
    final first = DateTime(month.year, month.month);
    final start = first.subtract(Duration(days: first.weekday - 1));
    final last = DateTime(month.year, month.month + 1, 0);
    final weeks = ((last.difference(start).inDays + 1) / 7).ceil();
    return _Swipe(
      onSwipe: onSwipe,
      child: Column(
        spacing: 6,
        children: [
          const _WeekdayLabels(),
          for (var w = 0; w < weeks; w++)
            Row(
              children: [
                for (var d = 0; d < 7; d++)
                  Expanded(
                    child: Builder(
                      builder: (context) {
                        final day = DateTime(
                          start.year,
                          start.month,
                          start.day + w * 7 + d,
                        );
                        return _DayCell(
                          day: day,
                          kinds: _kindsOn(items, day),
                          selected: DateUtils.isSameDay(day, selected),
                          faded: day.month != month.month,
                          onTap: () => onSelect(day),
                        );
                      },
                    ),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}

class _WeekStrip extends StatelessWidget {
  const _WeekStrip({
    super.key,
    required this.selected,
    required this.items,
    required this.onSelect,
    required this.onSwipe,
  });
  final DateTime selected;
  final List<CalendarItem> items;
  final ValueChanged<DateTime> onSelect;
  final ValueChanged<int> onSwipe;
  @override
  Widget build(BuildContext context) {
    final start = selected.subtract(Duration(days: selected.weekday - 1));
    return _Swipe(
      onSwipe: onSwipe,
      child: Column(
        spacing: 6,
        children: [
          const _WeekdayLabels(),
          Row(
            children: [
              for (var d = 0; d < 7; d++)
                Expanded(
                  child: Builder(
                    builder: (context) {
                      final day = DateTime(
                        start.year,
                        start.month,
                        start.day + d,
                      );
                      final count = items.where((i) => i.on(day)).length;
                      return Column(
                        children: [
                          _DayCell(
                            day: day,
                            kinds: _kindsOn(items, day),
                            selected: DateUtils.isSameDay(day, selected),
                            faded: false,
                            tall: true,
                            onTap: () => onSelect(day),
                          ),
                          Text(
                            count == 0 ? '' : '$count',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: context.muted,
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// "All" plus one chip per kind that has anything on it.
class _Filters extends StatelessWidget {
  const _Filters({
    required this.items,
    required this.only,
    required this.onToggle,
  });
  final List<CalendarItem> items;
  final Set<CalendarKind> only;
  final ValueChanged<CalendarKind?> onToggle;
  @override
  Widget build(BuildContext context) => Semantics(
    hint: context.tr('calendar.show_only_hint'),
    child: TmsChipRow(
      padding: 0,
      children: [
        TmsChip(
          label: context.tr('calendar.all'),
          selected: only.isEmpty,
          count: items.length,
          onTap: () => onToggle(null),
        ),
        for (final kind in CalendarKind.values)
          if (items.any((i) => i.kind == kind))
            TmsChip(
              label: kind.plural(context),
              color: only.contains(kind) ? null : kind.color,
              dot: !only.contains(kind),
              selected: only.contains(kind),
              count: items.where((i) => i.kind == kind).length,
              onTap: () => onToggle(kind),
            ),
      ],
    ),
  );
}
