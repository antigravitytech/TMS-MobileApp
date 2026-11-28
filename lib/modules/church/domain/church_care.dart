import '../../home/data/live_dashboard_data.dart';
import '../../workspace/domain/local_workspace.dart';
import '../../workspace/domain/workspace_kind.dart';

/// First-timer stages as the API names them, in order. The screen shows
/// `contacted` as "Called".
const firstTimerApiStages = ['new', 'contacted', 'visited', 'class', 'member'];

String? _id(Object? value) => switch (dashboardText(value)) {
  '' => null,
  final id => id,
};

List<String> _ids(Object? value) => value is List
    ? [
        for (final item in value)
          if (item is String && item.isNotEmpty)
            item
          else if (item is Map)
            ?_id(item['id'] ?? item['user_id']),
      ]
    : const [];

/// A unit notice. Fields follow `unit_notice`.
typedef UnitNotice = ({String id, String text, bool urgent, DateTime? at});

/// A unit duty. Fields follow `add_duty`.
typedef UnitDuty = ({String id, DateTime date, String duty, String? personId});

/// A church unit (choir, ushers…). Fields follow `save_unit`, `unit_members`,
/// `unit_notice` and `add_duty`.
class ChurchUnit {
  const ChurchUnit({
    required this.id,
    required this.name,
    this.description = '',
    this.meets = '',
    this.leaderId,
    this.memberIds = const [],
    this.notices = const [],
    this.duties = const [],
  });

  final String id, name, description, meets;
  final String? leaderId;
  final List<String> memberIds;
  final List<UnitNotice> notices;
  final List<UnitDuty> duties;

  static ChurchUnit? parse(DashboardJson row) {
    final id = dashboardText(row['id']);
    final name = dashboardText(row['name']);
    if (id.isEmpty || name.isEmpty) return null;
    return ChurchUnit(
      id: id,
      name: name,
      description: dashboardText(row['description']),
      meets: dashboardText(row['meets']),
      leaderId: _id(row['leader_id'] ?? dashboardObject(row['leader'])['id']),
      memberIds: _ids(row['member_ids'] ?? row['members']),
      notices: [
        for (final n in dashboardRows(row['notices']))
          if (dashboardText(n['id']) case final noticeId
              when noticeId.isNotEmpty)
            (
              id: noticeId,
              text: dashboardText(n['text']),
              urgent: n['urgent'] == true,
              at: dashboardDate(n['at'] ?? n['created_at'])?.toLocal(),
            ),
      ],
      duties: [
        for (final d in dashboardRows(row['duties']))
          if ((dashboardText(d['id']), dashboardDate(d['date'])) case (
            final dutyId,
            final date?,
          ) when dutyId.isNotEmpty)
            (
              id: dutyId,
              date: date,
              duty: dashboardText(d['duty']),
              personId: _id(d['person_id']),
            ),
      ]..sort((a, b) => a.date.compareTo(b.date)),
    );
  }

  /// Whether [me] leads the unit and may post notices and duties.
  bool ledBy(String? me) => me != null && leaderId == me;

  /// The record the Units tab renders: members as names, the newest urgent
  /// notice, and the next duty from [today].
  WorkspaceRecord toRecord(
    Map<String, String> names,
    String? me,
    DateTime today,
  ) {
    final urgent = notices.where((n) => n.urgent).lastOrNull;
    final next = duties.where((d) => !d.date.isBefore(today)).firstOrNull;
    return WorkspaceRecord(
      id: id,
      section: WorkspaceSection.units,
      title: name,
      notes: description,
      person: names[leaderId] ?? '',
      points: 0,
      fields: {
        'when': meets,
        'members': [
          for (final member in memberIds) names[member] ?? '',
        ].where((name) => name.isNotEmpty).join('\n'),
        if (ledBy(me))
          'me': 'lead'
        else if (memberIds.contains(me))
          'me': 'serve',
        if (urgent != null) 'urgent': urgent.text,
        if (next != null)
          'next': [next.duty, ?names[next.personId]].join(' · '),
      },
    );
  }
}

/// Reads a prayer request into the record the Prayer tab renders. Private
/// requests only arrive for admins and their authors. Fields follow
/// `add_prayer`, `pray` and `answer_prayer`.
WorkspaceRecord? churchPrayerRecord(DashboardJson row) {
  final id = dashboardText(row['id']);
  final text = dashboardText(row['text']);
  if (id.isEmpty || text.isEmpty) return null;
  final anonymous = row['anonymous'] == true;
  final answered =
      row['answered'] == true ||
      row['answered_at'] != null ||
      dashboardText(row['status']) == 'answered';
  final praying = row['praying'] ?? row['prayer_count'] ?? row['supporters'];
  return WorkspaceRecord(
    id: id,
    section: WorkspaceSection.prayers,
    title: text,
    person: anonymous ? '' : dashboardText(row['name']),
    date: dashboardDate(row['created_at'] ?? row['at'])?.toLocal(),
    notes: dashboardText(row['testimony']),
    status: answered ? WorkspaceStatus.done : WorkspaceStatus.todo,
    points: 0,
    fields: {
      'private': '${row['private'] == true}',
      'anonymous': '$anonymous',
      'praying':
          '${praying is List ? praying.length : dashboardInteger(praying)}',
      'iPray': '${row['i_pray'] == true || row['prayed'] == true}',
    },
  );
}

/// Reads a first-timer into the record the First-timers tab renders.
/// Fields follow `add_first_timer`, `first_timer_stage` and
/// `first_timer_assign`; [names] resolves the follow-up member.
WorkspaceRecord? churchFirstTimerRecord(
  DashboardJson row,
  Map<String, String> names,
) {
  final id = dashboardText(row['id']);
  final name = dashboardText(row['name']);
  if (id.isEmpty || name.isEmpty) return null;
  final stage = firstTimerApiStages
      .indexOf(dashboardText(row['stage'], 'new'))
      .clamp(0, firstTimerApiStages.length - 1);
  final followUp = _id(row['follow_up_id']);
  return WorkspaceRecord(
    id: id,
    section: WorkspaceSection.firstTimers,
    title: name,
    date: dashboardDate(row['first_visit']),
    notes: dashboardText(row['interest']),
    status: stage == firstTimerApiStages.length - 1
        ? WorkspaceStatus.done
        : WorkspaceStatus.pending,
    points: 0,
    fields: {
      'stage': '$stage',
      'followsUp': followUp == null ? '' : names[followUp] ?? '',
      'followUpId': ?followUp,
    },
  );
}
