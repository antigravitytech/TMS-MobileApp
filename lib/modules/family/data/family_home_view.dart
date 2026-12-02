import '../../bills/application/bills_controller.dart';
import '../../home/data/live_dashboard_data.dart';
import '../../school/data/school_items.dart';
import '../../school/data/school_repository.dart';
import '../../workspace/domain/local_workspace.dart';
import '../../workspace/domain/workspace_kind.dart';
import 'family_home_records.dart';

class FamilyHomeView {
  FamilyHomeView(this.data, this.space, DateTime now)
    : today = DateTime(now.year, now.month, now.day);

  final LiveHomeData data;
  final LocalWorkspace space;
  final DateTime today;

  DashboardJson get _family => data.object('family');

  WorkspaceRecord? get visitor {
    final visitor = dashboardObject(_family['visitor']);
    if (visitor['id'] is! String || visitor['state'] != 'waiting') return null;
    return familyVisitorRecord(visitor);
  }

  List<WorkspaceRecord> get errands => [
    for (final row in dashboardRows(_family['errands']))
      if (row['id'] is String) familyErrandRecord(row),
  ];

  List<SchoolItem> get reviews => [
    for (final row in data.rows('school'))
      if (row['status'] == 'done' &&
          row['can_check'] == true &&
          row['id'] is String &&
          row['title'] is String)
        schoolItemFromJson(row),
  ];

  int get schoolCheckCount =>
      dashboardCount(dashboardObject(_family['brief'])['homework']) ??
      reviews.length;

  Iterable<WorkspaceRecord> get _unpaid =>
      space.items(WorkspaceSection.bills).where((bill) => bill.outstanding > 0);

  List<WorkspaceRecord> get billsDue =>
      _unpaid.where((bill) => bill.dueOn?.isBefore(_tomorrow) ?? false).toList()
        ..sort((a, b) => a.dueOn!.compareTo(b.dueOn!));

  DateTime get _tomorrow => DateTime(today.year, today.month, today.day + 1);

  List<WorkspaceRecord> get overdueChores =>
      space.items(WorkspaceSection.chores).where((row) {
        final due = row.date;
        return due != null &&
            due.isBefore(today) &&
            row.status != WorkspaceStatus.done;
      }).toList();

  bool get hasShopping => space
      .items(WorkspaceSection.shopping)
      .any((row) => row.status != WorkspaceStatus.done);

  bool get attentionUnavailable =>
      data.failed.any(const {'family', 'space', 'school'}.contains);

  int get attentionCount =>
      reviews.length +
      billsDue.length +
      overdueChores.length +
      (visitor == null ? 0 : 1) +
      (hasShopping ? 1 : 0);

  List<WorkspaceRecord> get upcoming {
    final end = DateTime(today.year, today.month, today.day + 7);
    final schoolById = {for (final row in data.rows('school')) row['id']: row};
    return [
      for (final row in [
        ..._unpaid,
        ...space.items(WorkspaceSection.school).where((row) {
          final source = schoolById[row.id];
          return source != null &&
              source['status'] != 'checked' &&
              source['status'] != 'done';
        }),
      ])
        if (row.date case final due?
            when !due.isBefore(today) && due.isBefore(end))
          row,
    ]..sort((a, b) => a.date!.compareTo(b.date!));
  }

  List<({WorkspaceRecord person, int balance})> balances(
    List<WorkspaceRecord> members,
  ) {
    final names = {
      for (final person in members) ?person.fields['userId']: person,
    };
    return [
      for (final row in dashboardRows(_family['points']))
        if (names[row['user_id']] case final person?)
          (person: person, balance: dashboardInteger(row['points'])),
    ]..sort((a, b) => b.balance.compareTo(a.balance));
  }
}
