import '../../home/data/live_dashboard_data.dart';
import '../../home/data/live_space_projection.dart' show dashboardKobo;
import '../../workspace/domain/local_workspace.dart';
import '../../workspace/domain/workspace_entry.dart';
import '../../workspace/domain/workspace_kind.dart';

/// Gift methods the API accepts.
const churchGiftMethods = ['transfer', 'cash', 'pos', 'card'];

/// What a fund raises money for, as `save_fund` names it. Tithes and
/// offerings are built in.
const churchFundKinds = [
  'project',
  'welfare',
  'missions',
  'funeral',
  'wedding',
  'event',
  'other',
];

/// A fund from `GET /church/get-church/`. [target] is in kobo (0 = none).
class ChurchFund {
  const ChurchFund({
    required this.id,
    required this.name,
    required this.kind,
    this.target = 0,
    this.description = '',
    this.deadline,
    this.builtin = false,
  });

  final String id, name, kind, description;
  final int target;
  final DateTime? deadline;

  /// Built-in Tithes and Offerings funds cannot be deleted.
  final bool builtin;

  static ChurchFund? parse(DashboardJson row) {
    final id = dashboardText(row['id']);
    final name = dashboardText(row['name']);
    if (id.isEmpty || name.isEmpty) return null;
    return ChurchFund(
      id: id,
      name: name,
      kind: dashboardText(row['kind'], 'other'),
      target: dashboardKobo(row['target']),
      description: dashboardText(row['description']),
      deadline: dashboardDate(row['deadline']),
      builtin: row['builtin'] == true,
    );
  }

  /// The record the Giving tab renders. The API's `tithe` and `offering`
  /// kinds become the tab's `tithes` and `offerings`; [gifts] are the fund's
  /// payments, newest first.
  WorkspaceRecord toRecord(
    List<ChurchGift> gifts, [
    Map<String, String> names = const {},
  ]) {
    final own = [
      for (final gift in gifts)
        if (gift.fundId == id) gift,
    ];
    return WorkspaceRecord(
      id: id,
      section: WorkspaceSection.giving,
      title: name,
      notes: description,
      date: deadline,
      amount: target,
      paid: own.fold(0, (sum, gift) => sum + gift.amount),
      points: 0,
      fields: {
        // Giving this month, for the "This month" and KPI totals.
        'month':
            '${own.where((gift) => _sameMonth(gift.date, DateTime.now())).fold(0, (sum, gift) => sum + gift.amount)}',
        'kind': switch (kind) {
          'tithe' => 'tithes',
          'offering' => 'offerings',
          final other => other,
        },
        if (builtin) 'builtin': 'true',
      },
      entries: [
        for (final gift in own)
          WorkspaceEntry(
            kind: EntryKind.payment,
            date: gift.date,
            name: gift.name.isNotEmpty ? gift.name : names[gift.memberId] ?? '',
            method: gift.method,
            amount: gift.amount,
          ),
      ],
    );
  }
}

bool _sameMonth(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month;

/// A recorded gift. Fields follow the `record_giving` payload; [memberId]
/// is the member who gave, when they were picked.
typedef ChurchGift = ({
  String id,
  String fundId,
  int amount,
  String method,
  DateTime date,
  String name,
  String? memberId,
  String note,
});

ChurchGift? parseChurchGift(DashboardJson row) {
  final id = dashboardText(row['id']);
  final fundId = dashboardText(row['fund_id']);
  final date = dashboardDate(row['date'] ?? row['created_at']);
  if (id.isEmpty || fundId.isEmpty || date == null) return null;
  return (
    id: id,
    fundId: fundId,
    amount: dashboardKobo(row['amount']),
    method: dashboardText(row['method'], 'cash'),
    date: date,
    name: dashboardText(row['name']),
    memberId: switch (dashboardText(row['member_id'])) {
      '' => null,
      final member => member,
    },
    note: dashboardText(row['note']),
  );
}

/// A pledge towards a fund. Fields follow `add_pledge` and `pay_pledge`.
class ChurchPledge {
  const ChurchPledge({
    required this.id,
    required this.fundId,
    required this.name,
    required this.amount,
    this.paid = 0,
    this.due,
    this.memberIds = const [],
  });

  final String id, fundId, name;

  /// Pledged and paid amounts in kobo.
  final int amount, paid;
  final DateTime? due;
  final List<String> memberIds;

  int get outstanding => (amount - paid).clamp(0, amount);

  static ChurchPledge? parse(DashboardJson row) {
    final id = dashboardText(row['id']);
    final fundId = dashboardText(row['fund_id']);
    if (id.isEmpty || fundId.isEmpty) return null;
    final members = row['member_ids'];
    return ChurchPledge(
      id: id,
      fundId: fundId,
      name: dashboardText(row['name']),
      amount: dashboardKobo(row['amount']),
      paid: dashboardKobo(row['paid']),
      due: dashboardDate(row['due']),
      memberIds: members is List
          ? [
              for (final member in members)
                if (member is String && member.isNotEmpty) member,
            ]
          : const [],
    );
  }
}

/// Naira for the Church API, which takes numbers: whole naira as an
/// integer, otherwise two decimal places.
num churchAmount(int kobo) => kobo % 100 == 0
    ? kobo ~/ 100
    : double.parse((kobo / 100).toStringAsFixed(2));
