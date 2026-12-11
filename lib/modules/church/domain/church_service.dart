import '../../home/data/live_dashboard_data.dart';
import '../../workspace/domain/local_workspace.dart';
import '../../workspace/domain/workspace_kind.dart';

/// One slot on a service roster: a role filled by a member ([personId]) or
/// by someone without an account ([name]).
typedef RosterSlot = ({String role, String? personId, String name});

/// Head counts recorded for a service.
typedef ServiceAttendance = ({
  int men,
  int women,
  int children,
  int online,
  int firstTimers,
});

/// A church service from `GET /church/get-church/`. Field names follow the
/// `save_service`, `set_roster` and `record_attendance` payloads.
class ChurchService {
  const ChurchService({
    required this.id,
    required this.title,
    required this.date,
    this.time,
    this.venue = '',
    this.minister = '',
    this.theme = '',
    this.scripture = '',
    this.roster = const [],
    this.attendance,
  });

  final String id, title, venue, minister, theme, scripture;

  /// The service day; [time] is `HH:mm` when set.
  final DateTime date;
  final String? time;
  final List<RosterSlot> roster;
  final ServiceAttendance? attendance;

  int get total {
    final a = attendance;
    return a == null ? 0 : a.men + a.women + a.children + a.online;
  }

  /// The day and time together, for sorting and display.
  DateTime get at {
    final match = RegExp(r'^([01]\d|2[0-3]):([0-5]\d)').firstMatch(time ?? '');
    return match == null
        ? date
        : DateTime(
            date.year,
            date.month,
            date.day,
            int.parse(match[1]!),
            int.parse(match[2]!),
          );
  }

  static ChurchService? parse(DashboardJson row) {
    final id = dashboardText(row['id']);
    final title = dashboardText(row['title']);
    final date = dashboardDate(row['date']);
    if (id.isEmpty || title.isEmpty || date == null) return null;
    final attendance = dashboardObject(row['attendance']);
    final time = dashboardText(row['time']);
    return ChurchService(
      id: id,
      title: title,
      date: DateTime(date.year, date.month, date.day),
      time: time.isEmpty ? null : time,
      venue: dashboardText(row['venue']),
      minister: dashboardText(row['minister']),
      theme: dashboardText(row['theme']),
      scripture: dashboardText(row['scripture']),
      roster: [
        for (final slot in dashboardRows(row['roster']))
          if (dashboardText(slot['role']) case final role when role.isNotEmpty)
            (
              role: role,
              personId: switch (dashboardText(slot['person_id'])) {
                '' => null,
                final id => id,
              },
              name: dashboardText(
                slot['name'],
                dashboardText(dashboardObject(slot['person'])['first_name']),
              ),
            ),
      ],
      attendance: attendance.isEmpty
          ? null
          : (
              men: dashboardInteger(attendance['men']),
              women: dashboardInteger(attendance['women']),
              children: dashboardInteger(attendance['children']),
              online: dashboardInteger(attendance['online']),
              firstTimers: dashboardInteger(attendance['first_timers']),
            ),
    );
  }

  /// The record the Services tab renders: venue as `group`, minister as
  /// `person`, theme and scripture as notes, the roster as `serve` lines and
  /// the head counts as fields.
  /// [names] maps member IDs to display names for rostered members.
  WorkspaceRecord toRecord([Map<String, String> names = const {}]) =>
      WorkspaceRecord(
        id: id,
        section: WorkspaceSection.services,
        title: title,
        date: at,
        group: venue,
        person: minister,
        notes: [theme, scripture].where((part) => part.isNotEmpty).join(' · '),
        points: 0,
        status: attendance == null
            ? WorkspaceStatus.todo
            : WorkspaceStatus.done,
        fields: {
          'serve': [
            for (final slot in roster) '${_who(slot, names)}|${slot.role}',
          ].join('\n'),
          if (attendance case final a?) ...{
            'men': '${a.men}',
            'women': '${a.women}',
            'children': '${a.children}',
            'online': '${a.online}',
            'firstTimers': '${a.firstTimers}',
            'attendance': '$total',
          },
        },
      );

  /// Who fills [slot]; empty while nobody does, as a new service's
  /// default roles start out.
  static String _who(RosterSlot slot, Map<String, String> names) =>
      slot.name.isNotEmpty ? slot.name : names[slot.personId] ?? '';
}
