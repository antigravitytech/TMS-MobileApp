import 'plan_json.dart';
import 'project.dart';
import 'project_templates.dart';
import 'work_calendar.dart';

/// The steps of the New project wizard, in order.
enum ProjectStep { basics, level, people, work, review }

/// Someone on the team of a project being set up.
typedef DraftPerson = ({String id, String role, String title});

/// A project still being set up. It is kept on the device at once and on
/// the server a moment later, so a closed app never costs anyone their work.
class ProjectDraft {
  const ProjectDraft({
    required this.id,
    required this.owner,
    required this.start,
    this.updatedAt = '',
    this.step = 0,
    this.name = '',
    this.outcome = '',
    this.color = '#6658c0',
    this.due,
    this.confidential = false,
    this.mode = 'Simple',
    this.team = const [],
    this.invites = const [],
    this.confirmers = const [],
    this.everyone = false,
    this.base,
    this.plan,
    this.synced,
  });

  /// Null when the row has no id or team, so there is nothing to continue.
  static ProjectDraft? fromJson(Json d) {
    final id = jsonMaybe(d['id']);
    final team = [
      for (final m in jsonRows(d['team']))
        if (jsonMaybe(m['id']) case final who?)
          (
            id: who,
            role: jsonText(m['role'], 'member'),
            title: jsonText(m['title']),
          ),
    ];
    if (id == null || team.isEmpty) return null;
    ProjectTemplate? template(Object? v) {
      final row = jsonObject(v);
      return row['deliverables'] is List ? ProjectTemplate.fromJson(row) : null;
    }

    return ProjectDraft(
      id: id,
      updatedAt: jsonText(d['updated_at']),
      step: (jsonNumber(d['step'])?.toInt() ?? 0).clamp(
        0,
        ProjectStep.values.length - 1,
      ),
      name: jsonText(d['name']),
      outcome: jsonText(d['outcome']),
      color: jsonText(d['color'], '#6658c0'),
      start: parseDay(d['start']) ?? today(),
      due: parseDay(d['due']),
      confidential: d['visibility'] == 'confidential',
      mode: planModes.contains(d['mode']) ? d['mode'] as String : 'Simple',
      owner: jsonText(d['owner'], team.first.id),
      team: team,
      invites: [
        for (final i in jsonRows(d['invites']))
          if (jsonMaybe(i['email']) case final email?)
            (email: email, role: jsonText(i['role'], 'member')),
      ],
      confirmers: jsonTexts(d['confirmers']),
      everyone: d['confirm_rule'] == 'all',
      base: template(d['base']),
      plan: template(d['plan']),
      synced: jsonMaybe(d['synced']),
    );
  }

  final String id, name, outcome, color, mode, owner;

  /// When it last changed, in UTC. The newest copy of a draft wins.
  final String updatedAt;
  final int step;
  final DateTime start;
  final DateTime? due;
  final bool confidential;
  final List<DraftPerson> team;
  final List<NewProjectInvite> invites;
  final List<String> confirmers;

  /// Every confirmer must accept, not just one.
  final bool everyone;

  /// The template it started from, and the work plan made from it.
  final ProjectTemplate? base, plan;

  /// The [updatedAt] the server last confirmed.
  final String? synced;

  List<String> get teamIds => [for (final m in team) m.id];
  List<String> get managers => [
    for (final m in team)
      if (m.role == 'project_manager') m.id,
  ];

  /// People who can be given work or asked to confirm it.
  List<String> get workers => [
    for (final m in team)
      if (m.role != 'viewer') m.id,
  ];

  ProjectDraft copyWith({
    String? updatedAt,
    int? step,
    String? name,
    String? outcome,
    String? color,
    DateTime? start,
    DateTime? Function()? due,
    bool? confidential,
    String? mode,
    String? owner,
    List<DraftPerson>? team,
    List<NewProjectInvite>? invites,
    List<String>? confirmers,
    bool? everyone,
    ProjectTemplate? Function()? base,
    ProjectTemplate? Function()? plan,
    String? synced,
  }) => ProjectDraft(
    id: id,
    updatedAt: updatedAt ?? this.updatedAt,
    step: step ?? this.step,
    name: name ?? this.name,
    outcome: outcome ?? this.outcome,
    color: color ?? this.color,
    start: start ?? this.start,
    due: due == null ? this.due : due(),
    confidential: confidential ?? this.confidential,
    mode: mode ?? this.mode,
    owner: owner ?? this.owner,
    team: team ?? this.team,
    invites: invites ?? this.invites,
    confirmers: confirmers ?? this.confirmers,
    everyone: everyone ?? this.everyone,
    base: base == null ? this.base : base(),
    plan: plan == null ? this.plan : plan(),
    synced: synced ?? this.synced,
  );

  /// The body `save-draft` keeps.
  Json toJson() => {
    'id': id,
    'updated_at': updatedAt,
    'step': step,
    'name': name,
    'outcome': outcome,
    'color': color,
    'start': isoDay(start),
    'due': due == null ? '' : isoDay(due!),
    'visibility': confidential ? 'confidential' : 'public',
    'mode': mode,
    'owner': owner,
    'team': [
      for (final m in team) {'id': m.id, 'role': m.role, 'title': m.title},
    ],
    'invites': [
      for (final i in invites) {'email': i.email, 'role': i.role},
    ],
    'confirmers': confirmers,
    'confirm_rule': everyone ? 'all' : 'any',
    'base': base?.toJson(),
    'plan': plan?.toJson(),
  };

  Json toDevice() => {...toJson(), 'synced': ?synced};
}

/// The drafts to show: the newest copy of each, newest first. A draft the
/// server had and no longer has was finished or deleted on another device.
/// [remote] is null when the server couldn't be asked.
List<ProjectDraft> mergeDrafts(
  List<ProjectDraft> local,
  List<ProjectDraft>? remote,
) {
  final byId = {
    for (final d in local)
      if (remote == null ||
          d.synced != d.updatedAt ||
          remote.any((r) => r.id == d.id))
        d.id: d,
  };
  for (final d in remote ?? const <ProjectDraft>[]) {
    final mine = byId[d.id];
    if (mine == null || mine.updatedAt.compareTo(d.updatedAt) < 0) {
      byId[d.id] = d.copyWith(synced: d.updatedAt);
    }
  }
  return byId.values.toList()
    ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
}
