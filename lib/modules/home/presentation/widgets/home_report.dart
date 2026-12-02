part of '../home_screen.dart';

class _DailyReport extends StatelessWidget {
  const _DailyReport({required this.sent});
  final bool sent;
  @override
  Widget build(BuildContext context) => DesignCard(
    padding: const EdgeInsets.all(16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 16,
      children: [
        _ReportHeader(
          title: context.tr('common.daily_status_update'),
          subtitle: context.tr('home.for_ibrahim_musa_weekdays'),
        ),
        _ReportWeekStrip(
          days: [
            for (final (index, date) in reportWeekDates(DateTime.now()).indexed)
              (
                date: date,
                status: switch (index) {
                  6 when !sent => ReportDayStatus.pending,
                  0 || 3 => ReportDayStatus.missed,
                  _ => ReportDayStatus.logged,
                },
              ),
          ],
        ),
        _CardButton(
          context.tr(
            sent ? 'home.view_daily_report' : 'home.log_todays_report',
          ),
          color: context.foreground,
          background: context.raised,
          border: context.outline,
          onPressed: () => TmsRoute.reports.open(context),
        ),
      ],
    ),
  );
}

class _ReportHeader extends StatelessWidget {
  const _ReportHeader({required this.title, this.subtitle});

  final String title;
  final String? subtitle;

  @override
  Widget build(BuildContext context) => Row(
    spacing: 12,
    children: [
      Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          color: DesignColor.teal.withValues(alpha: .12),
          border: Border.all(color: DesignColor.teal.withValues(alpha: .22)),
          borderRadius: BorderRadius.circular(14),
        ),
        child: const Icon(TmsIcons.edit, color: DesignColor.teal, size: 20),
      ),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
            ),
            if (subtitle case final label?) _HomeCaption(label),
          ],
        ),
      ),
    ],
  );
}

class _LiveReportStatus extends StatelessWidget {
  const _LiveReportStatus(this.report, {required this.sent});

  final DashboardJson report;
  final bool sent;

  @override
  Widget build(BuildContext context) {
    if (sent) {
      return _StatusBadge(context.tr('home.sent_today'), DesignColor.green);
    }
    final routine = dashboardObject(report['routine']);
    final due = dashboardText(routine['due_time']).split(':');
    final hour = int.tryParse(due.first);
    final minute = due.length < 2 ? null : int.tryParse(due[1]);
    if (hour == null ||
        minute == null ||
        hour < 0 ||
        hour > 23 ||
        minute < 0 ||
        minute > 59) {
      return const SizedBox.shrink();
    }
    return _StatusBadge(
      context.tr(
        'home.live_due_by',
        namedArgs: {
          'time': TimeOfDay(hour: hour, minute: minute).format(context),
        },
      ),
      DesignColor.amber,
    );
  }
}

class _ReportWeekStrip extends StatelessWidget {
  const _ReportWeekStrip({required this.days, this.approvals = const {}});

  final List<ReportDay> days;
  final Map<DateTime, int> approvals;

  @override
  Widget build(BuildContext context) {
    final locale = context.locale.toString();
    final weekday = DateFormat.E(locale);
    final fullDate = DateFormat.yMMMMEEEEd(locale);
    final numbers = NumberFormat.decimalPattern(locale);
    return Row(
      textDirection: ui.TextDirection.ltr,
      children: [
        for (final (index, day) in days.indexed)
          Expanded(
            child: Tooltip(
              message: [
                '${fullDate.format(day.date)} · ${context.tr('home.report_day_${day.status.name}')}',
                if (approvals[day.date] case final count? when count > 0)
                  context.plural(
                    'home.report_day_approvals',
                    count,
                    namedArgs: {'count': numbers.format(count)},
                  ),
              ].join(' · '),
              child: Column(
                spacing: 6,
                children: [
                  _ReportDayMarker(
                    status: day.status,
                    today: index == days.length - 1,
                    hasApprovals: (approvals[day.date] ?? 0) > 0,
                  ),
                  Text(
                    index == days.length - 1
                        ? context.tr('common.today')
                        : weekday.format(day.date),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 11, color: context.muted),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _ReportDayMarker extends StatelessWidget {
  const _ReportDayMarker({
    required this.status,
    required this.today,
    required this.hasApprovals,
  });

  final ReportDayStatus status;
  final bool today, hasApprovals;

  @override
  Widget build(BuildContext context) {
    final color = switch (status) {
      ReportDayStatus.logged => DesignColor.green,
      ReportDayStatus.missed => DesignColor.red,
      ReportDayStatus.pending => DesignColor.amber,
      ReportDayStatus.unscheduled => context.outline,
    };
    final logged = status == ReportDayStatus.logged;
    return SizedBox.square(
      dimension: 26,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.center,
        children: [
          if (today)
            const CustomPaint(size: Size.square(26), painter: _DashedDay()),
          if (!today || logged)
            Container(
              width: today ? 19 : 26,
              height: today ? 19 : 26,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: logged ? color : null,
                border: logged ? null : Border.all(color: color, width: 1.6),
              ),
              child: logged
                  ? Icon(
                      TmsIcons.check,
                      size: today ? 11 : 14,
                      color: DesignColor.ink,
                    )
                  : null,
            ),
          if (hasApprovals)
            Positioned(
              right: -2,
              bottom: -1,
              child: Container(
                width: 9,
                height: 9,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: DesignColor.purple,
                  border: Border.all(color: context.panel, width: 1.5),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _DashedDay extends CustomPainter {
  const _DashedDay();
  @override
  void paint(Canvas canvas, Size size) {
    final pen = Paint()
      ..color = DesignColor.purple
      ..strokeWidth = 1.6
      ..style = PaintingStyle.stroke;
    final ring = (Offset.zero & size).deflate(1);
    for (var i = 0; i < 10; i++) {
      canvas.drawArc(ring, 2 * math.pi * i / 10, .39, false, pen);
    }
  }

  @override
  bool shouldRepaint(_DashedDay oldDelegate) => false;
}

class _LiveDailyReport extends ConsumerWidget {
  const _LiveDailyReport({
    required this.report,
    required this.week,
    required this.actions,
    required this.busy,
  });

  final DashboardJson report;
  final ReportWeek week;
  final LiveHomeActions actions;
  final bool busy;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final routine = dashboardObject(report['routine']);
    final history = ref.watch(profileStreakHistoryProvider).value;
    final cadence = switch (routine['frequency']) {
      'daily' => 'home.report_frequency_daily',
      'weekdays' => 'home.report_frequency_weekdays',
      'weekly' => 'home.report_frequency_weekly',
      'monthly' => 'home.report_frequency_monthly',
      _ => null,
    };
    final routineId = routine['id'];
    final logDate = week.logDate;
    final logDay = week.logDay;
    final canLog =
        routineId is String &&
        routineId.isNotEmpty &&
        logDate != null &&
        logDay != null;
    final logToday = logDay == week.today;
    return DesignCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: [
          _ReportHeader(
            title: dashboardText(routine['title']),
            subtitle: cadence == null ? null : context.tr(cadence),
          ),
          _ReportWeekStrip(
            days: week.days,
            approvals: {
              for (final day in history ?? const []) day.date: day.count,
            },
          ),
          _CardButton(
            context.tr(
              canLog
                  ? (logToday ? 'home.log_todays_report' : 'home.log_report')
                  : 'home.view_daily_report',
            ),
            color: context.foreground,
            background: context.raised,
            border: context.outline,
            onPressed: busy
                ? null
                : canLog
                ? () => _openReportForm(
                    context,
                    actions,
                    routineId,
                    logDate,
                    title: logToday
                        ? context.tr('home.log_todays_report')
                        : context.tr(
                            'home.log_report_for_date',
                            namedArgs: {
                              'date': DateFormat.yMMMd(
                                context.locale.toString(),
                              ).format(logDay),
                            },
                          ),
                  )
                : () => TmsRoute.reports.open(context),
          ),
        ],
      ),
    );
  }
}
