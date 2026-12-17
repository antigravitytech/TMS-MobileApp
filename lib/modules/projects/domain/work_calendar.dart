/// The working calendar plans are scheduled on: Monday to Friday without
/// Nigerian public holidays, eight hours a day. Dates are date-only.
library;

const workHoursPerDay = 8;

DateTime dayOf(DateTime d) => DateTime(d.year, d.month, d.day);

DateTime today() => dayOf(DateTime.now());

/// Adds calendar days. Built from parts so a clock change can't shift it.
DateTime addDays(DateTime d, int days) =>
    DateTime(d.year, d.month, d.day + days);

/// The Monday of [d]'s week.
DateTime mondayOf(DateTime d) => addDays(d, DateTime.monday - d.weekday);

/// `yyyy-MM-dd`, as the API stores plan dates.
String isoDay(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-'
    '${d.month.toString().padLeft(2, '0')}-'
    '${d.day.toString().padLeft(2, '0')}';

/// The date at the start of an API date or timestamp, or null.
DateTime? parseDay(Object? value) {
  if (value is! String || value.length < 10) return null;
  final date = DateTime.tryParse(value.substring(0, 10));
  return date == null ? null : dayOf(date);
}

const _fixed = {(1, 1), (5, 1), (6, 12), (10, 1), (12, 25), (12, 26)};

/// Holidays on other dates, such as one moved to the next weekday.
final _moved = {DateTime(2026, 12, 28)};

bool isWorkDay(DateTime d) =>
    d.weekday < DateTime.saturday &&
    !_fixed.contains((d.month, d.day)) &&
    !_moved.contains(dayOf(d));

/// [d], or the first working day after it.
DateTime nextWorkDay(DateTime d) {
  var day = dayOf(d);
  while (!isWorkDay(day)) {
    day = addDays(day, 1);
  }
  return day;
}

/// Moves [days] working days from [from]; a negative number goes back.
DateTime addWorkingDays(DateTime from, int days) {
  var day = nextWorkDay(from);
  final step = days < 0 ? -1 : 1;
  for (var left = days; left != 0;) {
    day = addDays(day, step);
    if (isWorkDay(day)) left -= step;
  }
  return day;
}

/// Working days from [a] to [b]: negative when [b] is earlier.
int workDiff(DateTime a, DateTime b) {
  final end = dayOf(b);
  var day = dayOf(a);
  final step = day.isBefore(end) ? 1 : -1;
  var count = 0;
  while (day != end) {
    day = addDays(day, step);
    if (isWorkDay(day)) count += step;
  }
  return count;
}

/// Working days from [from] to [to]; 0 when [to] isn't later.
int workingDaysBetween(DateTime from, DateTime to) {
  final days = workDiff(from, to);
  return days < 0 ? 0 : days;
}

/// Every working day from [a] to [b], both included.
List<DateTime> workDaysIn(DateTime a, DateTime b) => [
  for (var d = dayOf(a); !d.isAfter(b); d = addDays(d, 1))
    if (isWorkDay(d)) d,
];

/// The later of two dates.
DateTime laterOf(DateTime a, DateTime b) => b.isAfter(a) ? b : a;
