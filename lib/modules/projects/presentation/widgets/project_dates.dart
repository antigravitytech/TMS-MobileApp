part of '../project_detail_screen.dart';

/// A milestone or a task's due day on the Dates tab.
typedef _DateRow = ({DateTime day, bool milestone, String title, String who});

/// A month calendar marking milestones and due tasks, with the month's
/// dates listed under it. Picking a day lists just that day.
class _Dates extends StatefulWidget {
  const _Dates({required this.project});
  final ProjectDetail project;
  @override
  State<_Dates> createState() => _DatesState();
}

class _DatesState extends State<_Dates> {
  late DateTime _month = DateTime(_today.year, _today.month);
  DateTime? _day;

  static DateTime get _today => DateUtils.dateOnly(DateTime.now());

  List<_DateRow> get _rows {
    final p = widget.project;
    return [
      for (final m in p.milestones)
        if (m.date case final date?)
          (
            day: DateUtils.dateOnly(date),
            milestone: true,
            title: m.name,
            who: '',
          ),
      for (final t in p.tasks)
        if (t.state != PlanTaskState.cancelled)
          (
            day: DateUtils.dateOnly(t.end),
            milestone: false,
            title: t.title,
            who: p.nameOf(t.owner),
          ),
    ]..sort((a, b) => a.day.compareTo(b.day));
  }

  void _shift(int months) => setState(() {
    _month = DateTime(_month.year, _month.month + months);
    _day = null;
  });

  @override
  Widget build(BuildContext context) {
    final rows = _rows;
    if (rows.isEmpty) {
      return DesignEmpty(
        context.tr('common.nothing_here'),
        context.tr('project.dates_empty'),
        icon: TmsIcons.calendar,
      );
    }
    final day = _day;
    final shown = [
      for (final r in rows)
        if (day == null
            ? r.day.year == _month.year && r.day.month == _month.month
            : r.day == day)
          r,
    ];
    final locale = context.locale.toString();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 8,
      children: [
        DesignCard(
          padding: const EdgeInsets.fromLTRB(10, 6, 10, 12),
          child: Column(
            spacing: 6,
            children: [
              Row(
                children: [
                  IconButton(
                    tooltip: context.tr('project.dates.previous'),
                    icon: const Icon(TmsIcons.chevronBack, size: 18),
                    onPressed: () => _shift(-1),
                  ),
                  Expanded(
                    child: Text(
                      DateFormat('MMMM y', locale).format(_month),
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: context.tr('project.dates.next'),
                    icon: const Icon(TmsIcons.chevronNext, size: 18),
                    onPressed: () => _shift(1),
                  ),
                ],
              ),
              _MonthGrid(
                month: _month,
                today: _today,
                selected: day,
                rows: rows,
                onDay: (d) => setState(() => _day = d == _day ? null : d),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(
            day == null
                ? DateFormat('MMMM', locale).format(_month)
                : DateFormat('EEEE d MMMM', locale).format(day),
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
          ),
        ),
        if (shown.isEmpty)
          DesignLabel(
            context.tr(
              day == null
                  ? 'project.dates.month_empty'
                  : 'project.dates.day_empty',
            ),
          ),
        for (final r in shown) _DateCard(row: r, today: _today),
      ],
    );
  }
}

/// Monday-first weeks of [month]; each day shows a dot per kind of date.
class _MonthGrid extends StatelessWidget {
  const _MonthGrid({
    required this.month,
    required this.today,
    required this.selected,
    required this.rows,
    required this.onDay,
  });
  final DateTime month, today;
  final DateTime? selected;
  final List<_DateRow> rows;
  final ValueChanged<DateTime> onDay;

  @override
  Widget build(BuildContext context) {
    final locale = context.locale.toString();
    final first = month.subtract(Duration(days: month.weekday - 1));
    final days = DateUtils.getDaysInMonth(month.year, month.month);
    final weeks = ((month.weekday - 1 + days) / 7).ceil();
    final weekday = DateFormat.E(locale);
    Widget cell(DateTime d) {
      final inMonth = d.month == month.month;
      final here = rows.where((r) => r.day == d);
      final isSelected = d == selected;
      return Expanded(
        child: Semantics(
          button: inMonth,
          selected: isSelected,
          excludeSemantics: true,
          label: DateFormat.MMMMEEEEd(locale).format(d),
          child: InkWell(
            onTap: inMonth ? () => onDay(d) : null,
            borderRadius: BorderRadius.circular(10),
            child: Container(
              height: 44,
              margin: const EdgeInsets.all(1.5),
              decoration: BoxDecoration(
                color: isSelected
                    ? DesignColor.purple.withValues(alpha: .18)
                    : null,
                borderRadius: BorderRadius.circular(10),
                border: d == today
                    ? Border.all(color: context.lavender, width: 1.5)
                    : null,
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                spacing: 4,
                children: [
                  Text(
                    '${d.day}',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: d == today || isSelected
                          ? FontWeight.w700
                          : FontWeight.w500,
                      color: inMonth
                          ? context.foreground
                          : context.muted.withValues(alpha: .4),
                    ),
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    spacing: 3,
                    children: [
                      if (inMonth && here.any((r) => r.milestone))
                        _dot(DesignColor.amber),
                      if (inMonth && here.any((r) => !r.milestone))
                        _dot(context.lavender),
                      if (!inMonth || here.isEmpty) const SizedBox(height: 5),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return Column(
      children: [
        Row(
          children: [
            for (var i = 0; i < 7; i++)
              Expanded(
                child: Text(
                  weekday.format(first.add(Duration(days: i))),
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 11.5, color: context.muted),
                ),
              ),
          ],
        ),
        const SizedBox(height: 4),
        for (var w = 0; w < weeks; w++)
          Row(
            children: [
              for (var i = 0; i < 7; i++)
                cell(DateTime(first.year, first.month, first.day + w * 7 + i)),
            ],
          ),
      ],
    );
  }

  static Widget _dot(Color color) => Container(
    width: 5,
    height: 5,
    decoration: BoxDecoration(color: color, shape: BoxShape.circle),
  );
}

class _DateCard extends StatelessWidget {
  const _DateCard({required this.row, required this.today});
  final _DateRow row;
  final DateTime today;

  @override
  Widget build(BuildContext context) {
    final day = DateFormat('EEE d', context.locale.toString());
    return DesignCard(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      color: row.milestone
          ? Color.alphaBlend(
              DesignColor.amber.withValues(alpha: .1),
              context.panel,
            )
          : null,
      child: Row(
        spacing: 12,
        children: [
          SizedBox(
            width: 52,
            child: Text(
              day.format(row.day),
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: row.day.isBefore(today)
                    ? context.muted
                    : context.lavender,
              ),
            ),
          ),
          Icon(
            row.milestone ? TmsIcons.flag : TmsIcons.checkSquare,
            size: 17,
            color: row.milestone ? DesignColor.amber : context.muted,
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  row.title,
                  style: TextStyle(
                    fontWeight: row.milestone
                        ? FontWeight.w700
                        : FontWeight.w500,
                  ),
                ),
                if (row.who.isNotEmpty) DesignLabel(row.who),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
