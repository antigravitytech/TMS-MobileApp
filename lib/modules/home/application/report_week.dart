import '../data/live_dashboard_data.dart';

enum ReportDayStatus { logged, missed, pending, unscheduled }

typedef ReportDay = ({DateTime date, ReportDayStatus status});

DateTime _calendarDay(DateTime date) =>
    DateTime.utc(date.year, date.month, date.day);

DateTime? _occurrenceDay(Object? value) {
  final date = dashboardDate(value);
  return date == null ? null : _calendarDay(date);
}

List<DateTime> reportWeekDates(DateTime today) => [
  for (var offset = 6; offset >= 0; offset--)
    _calendarDay(today).subtract(Duration(days: offset)),
];

ReportDayStatus _status(DashboardJson occurrence) {
  if (occurrence['log'] != null) return ReportDayStatus.logged;
  return switch (occurrence['state']) {
    'done' || 'late' => ReportDayStatus.logged,
    'missed' || 'closed' => ReportDayStatus.missed,
    'open' || 'overdue' || 'notyet' || 'catchup' => ReportDayStatus.pending,
    _ => ReportDayStatus.unscheduled,
  };
}

class ReportWeek {
  ReportWeek.fromRoutine(DashboardJson report, DateTime now) {
    final current = dashboardObject(report['current_occurrence']);
    final currentDate = _occurrenceDay(current['date']);
    // The API supplies today's date in the workspace timezone when scheduled.
    today =
        currentDate != null &&
            current['state'] != 'upcoming' &&
            current['state'] != 'catchup' &&
            current['state'] != 'missed'
        ? currentDate
        : _calendarDay(now);
    final occurrences = <DateTime, DashboardJson>{
      for (final occurrence in dashboardRows(report['occurrences']))
        ?_occurrenceDay(occurrence['date']): occurrence,
      ?currentDate: current,
    };
    days = [
      for (final date in reportWeekDates(today))
        (date: date, status: _status(occurrences[date] ?? const {})),
    ];

    final available = <DateTime, String>{
      for (final entry in occurrences.entries)
        if (_canLog(entry.value)) entry.key: entry.value['date'] as String,
    };
    final catchUps = report['catch_up_dates'];
    for (final raw
        in catchUps is List ? catchUps.whereType<String>() : const <String>[]) {
      final date = _occurrenceDay(raw);
      if (date == null) continue;
      final occurrence = occurrences[date] ?? const <String, dynamic>{};
      if (occurrence['can_log'] != false &&
          _status(occurrence) != ReportDayStatus.logged) {
        available[date] = raw;
      }
    }
    final dates = available.keys.where((date) => !date.isAfter(today)).toList()
      ..sort();
    logDay = dates.lastOrNull;
    logDate = available[logDay];
  }

  late final DateTime today;
  late final List<ReportDay> days;
  late final String? logDate;
  late final DateTime? logDay;

  bool get loggedToday => days.last.status == ReportDayStatus.logged;

  static bool _canLog(DashboardJson occurrence) {
    if (_status(occurrence) == ReportDayStatus.logged) return false;
    final allowed = occurrence['can_log'];
    if (allowed is bool) return allowed;
    return const {'open', 'overdue', 'catchup'}.contains(occurrence['state']);
  }
}
