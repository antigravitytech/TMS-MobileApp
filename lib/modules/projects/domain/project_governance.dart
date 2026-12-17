part of 'project_controls.dart';

class ProjectRisk {
  ProjectRisk({
    required this.id,
    required this.title,
    required this.owner,
    required this.opened,
    this.issue = false,
    this.impact = 'Medium',
    this.likelihood = 'Medium',
    this.next = '',
    this.open = true,
    Json? rest,
  }) : rest = rest ?? {};

  factory ProjectRisk.fromJson(Json r, DateTime start) => ProjectRisk(
    id: jsonText(r['id']),
    title: jsonText(r['title']),
    owner: jsonText(r['owner']),
    opened: parseDay(r['opened']) ?? start,
    issue: r['type'] == 'Issue',
    impact: jsonText(r['impact']),
    likelihood: jsonText(r['likelihood']),
    next: jsonText(r['next']),
    open: r['status'] != 'closed',
    rest: r,
  );

  final String id, title, owner, impact, likelihood, next;
  final DateTime opened;

  /// An issue has already happened; a risk might.
  final bool issue;
  bool open;
  final Json rest;

  Json toJson() => {
    ...rest,
    'id': id,
    'type': issue ? 'Issue' : 'Risk',
    'title': title,
    'owner': owner,
    'impact': impact,
    'likelihood': likelihood,
    'next': next,
    if (!rest.containsKey('opened')) 'opened': isoDay(opened),
    'status': open ? 'open' : 'closed',
  };
}

enum ChangeStatus {
  pending,
  approved,
  rejected;

  static ChangeStatus parse(Object? code) =>
      values.firstWhere((s) => s.name == code, orElse: () => pending);
}

class ScopeChange {
  ScopeChange({
    required this.id,
    required this.title,
    required this.by,
    required this.at,
    this.status = ChangeStatus.pending,
    this.days = 0,
    this.cost = 0,
    this.deliverables = const [],
    this.milestones = const [],
    this.approvers = const [],
    this.slipTask,
    this.slipDays = 0,
    this.decidedBy,
    this.decidedAt,
    Json? rest,
  }) : rest = rest ?? {};

  factory ScopeChange.fromJson(Json c, DateTime start) {
    final impact = jsonObject(c['impact']);
    final apply = jsonObject(c['apply']);
    return ScopeChange(
      id: jsonText(c['id']),
      title: jsonText(c['title']),
      by: jsonText(c['by']),
      at: parseDay(c['at']) ?? start,
      status: ChangeStatus.parse(c['status']),
      days: jsonNumber(impact['days'])?.toInt() ?? 0,
      cost: jsonNumber(impact['cost'])?.toDouble() ?? 0,
      deliverables: jsonTexts(impact['deliverables']),
      milestones: jsonTexts(impact['milestones']),
      approvers: jsonTexts(c['approvers']),
      slipTask: jsonMaybe(apply['task']),
      slipDays: jsonNumber(apply['slip'])?.toInt() ?? 0,
      decidedBy: jsonMaybe(c['decided_by']),
      decidedAt: parseDay(c['decided_at']),
      rest: c,
    );
  }

  final String id, title, by;
  final DateTime at;
  ChangeStatus status;

  /// What it adds: working days, naira, deliverable names, and the
  /// milestones it moves.
  final int days;
  final double cost;
  final List<String> deliverables, milestones, approvers;

  /// Set when the change came from a delay preview: approving it makes
  /// this task longer by [slipDays].
  final String? slipTask;
  final int slipDays;
  String? decidedBy;
  DateTime? decidedAt;
  final Json rest;

  Json toJson() =>
      {
          ...rest,
          'id': id,
          'title': title,
          'by': by,
          if (!rest.containsKey('at')) 'at': isoDay(at),
          'status': status.name,
          'impact': {
            ...jsonObject(rest['impact']),
            'days': days,
            'cost': cost,
            'deliverables': deliverables,
            'milestones': milestones,
          },
          'approvers': approvers,
          if (slipTask != null) 'apply': {'task': slipTask, 'slip': slipDays},
        }
        ..put('decided_by', decidedBy)
        ..put('decided_at', isoOrNull(decidedAt));
}

enum GateStatus {
  notStarted('not_started'),
  requested('requested'),
  approved('approved'),
  conditional('conditional'),
  rejected('rejected');

  const GateStatus(this.code);
  final String code;
  static GateStatus parse(Object? code) =>
      values.firstWhere((s) => s.code == code, orElse: () => notStarted);
}

class GateEvidence {
  GateEvidence(this.name, {this.done = false});
  final String name;
  bool done;
}

typedef GateCondition = ({String text, String owner, DateTime? due});

class StageGate {
  StageGate({
    required this.id,
    required this.name,
    this.mandatory = true,
    this.status = GateStatus.notStarted,
    List<GateEvidence>? evidence,
    this.conditions = const [],
    this.decidedBy,
    this.at,
    this.requested,
    this.reason,
    Json? rest,
  }) : evidence = evidence ?? [],
       rest = rest ?? {};

  factory StageGate.fromJson(Json g) => StageGate(
    id: jsonText(g['id']),
    name: jsonText(g['name']),
    mandatory: g['mandatory'] == true,
    status: GateStatus.parse(g['status']),
    evidence: [
      for (final e in jsonRows(g['evidence']))
        GateEvidence(jsonText(e['name']), done: e['done'] == true),
    ],
    conditions: [
      for (final c in jsonRows(g['conditions']))
        (
          text: jsonText(c['text']),
          owner: jsonText(c['owner']),
          due: parseDay(c['due']),
        ),
    ],
    decidedBy: jsonMaybe(g['decided_by']),
    at: parseDay(g['at']),
    requested: parseDay(g['requested']),
    reason: jsonMaybe(g['reason']),
    rest: g,
  );

  final String id, name;
  final bool mandatory;
  GateStatus status;
  final List<GateEvidence> evidence;

  /// What must still be done after a conditional approval.
  List<GateCondition> conditions;
  String? decidedBy, reason;
  DateTime? at, requested;
  final Json rest;

  int get ready => evidence.where((e) => e.done).length;

  Json toJson() =>
      {
          ...rest,
          'id': id,
          'name': name,
          'mandatory': mandatory,
          'status': status.code,
          'evidence': [
            for (final e in evidence) {'name': e.name, 'done': e.done},
          ],
          'conditions': [
            for (final c in conditions)
              {'text': c.text, 'owner': c.owner, 'due': isoOrNull(c.due)},
          ],
        }
        ..put('decided_by', decidedBy)
        ..put('at', isoOrNull(at))
        ..put('requested', isoOrNull(requested))
        ..put('reason', reason);
}

class ProjectDecision {
  ProjectDecision({
    required this.id,
    required this.title,
    this.decided = false,
    this.decision = '',
    this.by,
    this.at,
    this.requested,
    this.requiredBy,
    this.affects = const [],
    this.dailyCost,
    this.version,
    this.reason = '',
    Json? rest,
  }) : rest = rest ?? {};

  factory ProjectDecision.fromJson(Json d) => ProjectDecision(
    id: jsonText(d['id']),
    title: jsonText(d['title']),
    decided: jsonText(d['status'], 'pending') != 'pending',
    decision: jsonText(d['decision']),
    by: jsonMaybe(d['by']),
    at: parseDay(d['at']),
    requested: parseDay(d['requested']),
    requiredBy: parseDay(d['required_by']),
    affects: jsonTexts(d['affects']),
    dailyCost: jsonNumber(d['daily_cost'])?.toDouble(),
    version: jsonNumber(d['version'])?.toInt(),
    reason: jsonText(d['reason']),
    rest: d,
  );

  final String id, title, reason;
  bool decided;

  /// As recorded: `Approved`, `Declined` or a gate's outcome.
  String decision;
  String? by;
  DateTime? at;
  final DateTime? requested, requiredBy;

  /// What the decision holds up, by name.
  final List<String> affects;

  /// What each day of waiting costs, when someone worked it out.
  final double? dailyCost;

  /// The deliverable version it was about.
  final int? version;
  final Json rest;

  bool get approved => decision == 'Approved';

  Json toJson() =>
      {
          ...rest,
          'id': id,
          'title': title,
          'status': decided ? 'decided' : 'pending',
        }
        ..put('decision', decision.isEmpty ? null : decision)
        ..put('by', by)
        ..put('at', isoOrNull(at))
        ..put('requested', isoOrNull(requested))
        ..put('required_by', isoOrNull(requiredBy))
        ..put('affects', affects.isEmpty ? null : affects)
        ..put('reason', reason.isEmpty ? null : reason);
}

class Benefit {
  Benefit(this.rest);
  final Json rest;
  String get id => jsonText(rest['id']);
  String get name => jsonText(rest['name']);
  String get baseline => jsonText(rest['baseline']);
  String get target => jsonText(rest['target']);
  String get owner => jsonText(rest['owner']);
  String get status => jsonText(rest['status']);
  DateTime? get due => parseDay(rest['due']);
  Json toJson() => rest;
}
