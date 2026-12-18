import '../../home/data/live_dashboard_data.dart';

/// A workspace member who can lead or join a committee.
/// A workspace member: user id, name, and their job title or email.
typedef AlumniMember = ({String id, String name, String detail, String? photo});

/// One card on a committee column. [index] is its position in the column,
/// which `remove_card` uses.
typedef AlumniCard = ({int index, String title});

/// A column of the Alumni `committees` board module.
class AlumniCommittee {
  const AlumniCommittee({
    required this.id,
    required this.name,
    required this.lead,
    required this.memberIds,
    required this.memberNames,
    required this.cards,
  });

  final String id, name;

  /// The lead as the server sends it: a user ID or a display name.
  final String lead;
  final List<String> memberIds, memberNames;
  final List<AlumniCard> cards;

  /// Display names, resolving IDs through [people] when they match.
  String leadName(List<AlumniMember> people) => _name(lead, people);
  List<String> members(List<AlumniMember> people) => [
    for (final (i, id) in memberIds.indexed)
      i < memberNames.length && memberNames[i].isNotEmpty
          ? memberNames[i]
          : _name(id, people),
  ];

  static String _name(String value, List<AlumniMember> people) =>
      people.where((p) => p.id == value).firstOrNull?.name ?? value;
}

/// Parses the `committees` board. Cards come from each column's `items`
/// (their order is the `remove_card` index). When a column omits them, the
/// module's rows with a matching `column_id` are used in order, so a card
/// never lands in another column.
List<AlumniCommittee> parseAlumniBoard(DashboardJson? module) {
  if (module == null) return const [];
  final rows = dashboardRows(module['items']);
  return [
    for (final column in dashboardRows(module['columns']))
      if (dashboardText(column['id']) case final id when id.isNotEmpty)
        _column(column, id, rows),
  ];
}

AlumniCommittee _column(
  DashboardJson column,
  String id,
  List<DashboardJson> rows,
) {
  final own = column['items'];
  final titles = own is List
      ? [
          for (final card in own)
            card is String
                ? card
                : card is Map
                ? dashboardText(card['title'], dashboardText(card['text']))
                : '',
        ]
      : [
          for (final row in rows)
            if (dashboardText(row['column_id']) == id)
              dashboardText(row['title'], dashboardText(row['text'])),
        ];
  final ids = <String>[], names = <String>[];
  final members = column['members'];
  if (members is List) {
    for (final member in members) {
      if (member is String && member.isNotEmpty) {
        ids.add(member);
        names.add('');
      } else if (member is Map) {
        final json = DashboardJson.from(member);
        final user = dashboardObject(json['user']);
        final memberId = dashboardText(
          json['user_id'],
          dashboardText(user['id'], dashboardText(json['id'])),
        );
        if (memberId.isEmpty) continue;
        ids.add(memberId);
        names.add(
          dashboardText(
            json['name'],
            [
              dashboardText(user['first_name']),
              dashboardText(user['last_name']),
            ].where((part) => part.isNotEmpty).join(' '),
          ),
        );
      }
    }
  }
  final lead = column['lead'];
  return AlumniCommittee(
    id: id,
    name: dashboardText(column['name'], dashboardText(column['title'])),
    lead: lead is Map
        ? dashboardText(
            DashboardJson.from(lead)['id'],
            dashboardText(DashboardJson.from(lead)['name']),
          )
        : dashboardText(lead),
    memberIds: ids,
    memberNames: names,
    cards: [
      for (final (index, title) in titles.indexed)
        if (title.isNotEmpty) (index: index, title: title),
    ],
  );
}
