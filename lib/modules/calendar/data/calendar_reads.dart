import '../../../core/network/network_calls_repository.dart';
import '../../admin/domain/admin.dart' show RoutineKind;
import '../../authentication/domain/account.dart';
import '../domain/calendar_item.dart';
import 'live_meetings_repository.dart';

typedef BusyInterval = ({DateTime start, DateTime end, String? label});
typedef Availability = ({
  bool offDay,
  List<DateTime> slots,
  List<BusyInterval> busy,
});

class CalendarReads {
  const CalendarReads(this.network);
  final NetworkCallsRepository network;
  String _day(DateTime date) => date.toIso8601String().split('T').first;
  Future<Meeting> meeting(String id) async {
    final row = accountPayload(
      await network.get<Json>(
        '/calendar/get-meeting/${Uri.encodeComponent(id)}/',
      ),
    );
    return parseCalendar(() => readMeeting(row));
  }

  Future<Availability> availability(
    String workspace,
    String user,
    DateTime date,
    int minutes,
  ) async {
    final data = accountPayload(
      await network.get<Json>(
        '/calendar/get-availability/${Uri.encodeComponent(workspace)}/${Uri.encodeComponent(user)}/',
        queryParameters: {'date': _day(date), 'duration': minutes},
      ),
    );
    return parseCalendar(
      () => (
        offDay: data['work_start'] == null,
        busy: [
          for (final row in (data['busy'] as List? ?? const []).cast<Json>())
            (
              start: DateTime.parse(row['start_at'] as String).toLocal(),
              end: DateTime.parse(row['end_at'] as String).toLocal(),
              label: row['label'] as String?,
            ),
        ],
        slots: [
          for (final slot in (data['slots'] as List).cast<Json>())
            DateTime.parse(slot['start_at'] as String).toLocal(),
        ],
      ),
    );
  }

  Future<List<CalendarItem>> feed(String workspace, DateTime month) async {
    final first = DateTime(month.year, month.month, 1);
    final monday = DateTime(first.year, first.month, 2 - first.weekday);
    final rows = accountPayload(
      await network.get<List<dynamic>>(
        '/calendar/get-feed/${Uri.encodeComponent(workspace)}/',
        queryParameters: {
          'date_from': _day(monday),
          'date_to': _day(DateTime(monday.year, monday.month, monday.day + 41)),
        },
      ),
    );
    return parseCalendar(
      () => [for (final row in rows.cast<Json>()) _item(row)],
    );
  }

  CalendarItem _item(Json row) {
    final date = DateTime.parse(row['date'] as String);
    final kind = CalendarKind.values.byName(row['kind'] as String);
    final status = row['status'] as String?;
    final start = DateTime.tryParse(
      row['start_at'] as String? ?? '',
    )?.toLocal();
    return CalendarItem(
      id: row['id'] as String,
      kind: kind,
      title: row['title'] as String,
      start: start ?? date,
      day: date,
      end: DateTime.tryParse(row['end_at'] as String? ?? '')?.toLocal(),
      allDay: start == null,
      detail: row['subtitle'] as String? ?? '',
      recordId: row['ref_id'] as String,
      status: status,
      // A routine's status carries its kind: a report or a task.
      routine: kind == CalendarKind.routine
          ? RoutineKind.values.asNameMap()[status]
          : null,
      done: row['done'] == true,
    );
  }
}
