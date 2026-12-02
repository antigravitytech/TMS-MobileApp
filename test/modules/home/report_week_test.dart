import 'package:flutter_test/flutter_test.dart';
import 'package:sabi_pipu_tms/modules/home/application/report_week.dart';

void main() {
  final now = DateTime(2026, 11, 27, 23, 30);

  test('report week orders the previous six days and uses workspace Today', () {
    final week = ReportWeek.fromRoutine({
      'current_occurrence': {'date': '2026-11-28', 'state': 'open'},
      'occurrences': [
        {'date': '2026-11-27', 'state': 'done'},
        {'date': '2026-11-24', 'state': 'missed'},
        {'date': '2026-11-26', 'state': 'late'},
        {'date': '2026-11-30', 'state': 'upcoming'},
      ],
    }, now);

    expect(week.days.map((day) => day.date.day), [22, 23, 24, 25, 26, 27, 28]);
    expect(week.days.map((day) => day.status), [
      ReportDayStatus.unscheduled,
      ReportDayStatus.unscheduled,
      ReportDayStatus.missed,
      ReportDayStatus.unscheduled,
      ReportDayStatus.logged,
      ReportDayStatus.logged,
      ReportDayStatus.pending,
    ]);
    expect(week.logDate, '2026-11-28');
  });

  test(
    'closed reporting preserves permissions and offers the latest catch-up',
    () {
      final week = ReportWeek.fromRoutine({
        'current_occurrence': {
          'date': '2026-11-28',
          'state': 'overdue',
          'can_log': false,
        },
        'catch_up_dates': ['2026-11-26', '2026-11-27', '2026-11-25'],
        'occurrences': [
          {
            'date': '2026-11-27',
            'log': {'id': 'fixture-log'},
          },
        ],
      }, now);

      expect(week.logDate, '2026-11-26');
      expect(week.days.last.date, DateTime.utc(2026, 11, 28));
    },
  );
}
