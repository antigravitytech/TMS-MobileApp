import 'plan_json.dart';
import 'work_calendar.dart';

part 'plan_task.dart';

enum DeliverableState {
  notStarted('not_started'),
  inProgress('in_progress'),
  submitted('submitted'),
  accepted('accepted'),
  returned('returned'),
  changed('changed'),
  notRecorded('not_recorded'),
  cancelled('cancelled');

  const DeliverableState(this.code);
  final String code;
  static DeliverableState parse(Object? code) =>
      values.firstWhere((s) => s.code == code, orElse: () => notStarted);
}

enum PlanTaskState {
  todo,
  doing,
  blocked,
  done,
  cancelled;

  static PlanTaskState parse(Object? code) =>
      values.firstWhere((s) => s.name == code, orElse: () => todo);
}

/// A file attached as evidence. Without a [url] there is nothing to open.
class EvidenceFile {
  EvidenceFile({required this.name, required this.at, Json? rest})
    : rest = rest ?? {};
  factory EvidenceFile.fromJson(Json j, String at) => EvidenceFile(
    name: jsonText(j['name']),
    at: jsonText(j['at'], at),
    rest: j,
  );
  final String name, at;
  final Json rest;
  String? get url => jsonMaybe(rest['url']);
  DateTime? get day => parseDay(at);
  Json toJson() => {...rest, 'name': name, 'at': at};
}

/// Something someone accepts, like "Design package". Tasks hang off it.
/// People are ids. [rest] keeps fields this app doesn't read, so saving the
/// plan never loses them.
class Deliverable {
  Deliverable({
    required this.id,
    required this.name,
    required this.owner,
    required this.reviewer,
    this.accept = '',
    this.phase,
    this.weight = 1,
    this.required = true,
    this.state = DeliverableState.notStarted,
    this.version = 1,
    this.acceptedVersion,
    this.acceptedBy,
    this.acceptedAt,
    this.returnReason = '',
    this.due,
    this.budget,
    this.submittedBy,
    this.submittedAt,
    List<String>? reviewers,
    List<({String by, String at})>? approvals,
    List<EvidenceFile>? evidence,
    List<PlanNote>? history,
    Json? rest,
  }) : reviewers = reviewers ?? [],
       approvals = approvals ?? [],
       evidence = evidence ?? [],
       history = history ?? [],
       rest = rest ?? {};

  factory Deliverable.fromJson(
    Json d, {
    required String at,
    String accepts = '',
  }) => Deliverable(
    id: jsonText(d['id']),
    name: jsonText(d['name']),
    owner: jsonText(d['owner']),
    reviewer: jsonText(d['reviewer'], accepts),
    accept: jsonText(d['accept']),
    phase: jsonMaybe(d['phase']),
    weight: jsonNumber(d['weight'])?.toDouble() ?? 1,
    required: d['required'] != false,
    state: DeliverableState.parse(d['state']),
    version: jsonNumber(d['version'])?.toInt() ?? 1,
    acceptedVersion: jsonNumber(d['accepted_version'])?.toInt(),
    acceptedBy: jsonMaybe(d['accepted_by']),
    acceptedAt: parseDay(d['accepted_at']),
    returnReason: jsonText(d['return_reason']),
    due: parseDay(d['due']),
    budget: jsonNumber(d['budget'])?.toDouble(),
    submittedBy: jsonMaybe(d['submitted_by']),
    submittedAt: parseDay(d['submitted_at']),
    reviewers: jsonTexts(d['reviewers']),
    approvals: [
      for (final a in jsonRows(d['approvals']))
        (by: jsonText(a['by']), at: jsonText(a['at'], at)),
    ],
    evidence: [
      for (final e in jsonRows(d['evidence'])) EvidenceFile.fromJson(e, at),
    ],
    history: [for (final h in jsonRows(d['history'])) PlanNote.fromJson(h, at)],
    rest: d,
  );

  final String id;
  String name, owner, reviewer, accept, returnReason;
  String? phase;

  /// Its share of accepted delivery. Optional work doesn't count.
  double weight;
  bool required;
  DeliverableState state;
  int version;
  int? acceptedVersion;
  String? acceptedBy, submittedBy;
  DateTime? acceptedAt, due, submittedAt;

  /// Its share of the budget, in naira, for earned value.
  double? budget;

  /// Its own confirmers; empty when it follows the project's.
  List<String> reviewers;
  List<({String by, String at})> approvals;
  final List<EvidenceFile> evidence;
  final List<PlanNote> history;
  final Json rest;

  /// Accepted, and not changed since.
  bool get accepted =>
      state == DeliverableState.accepted && acceptedVersion == version;
  bool get cancelled => state == DeliverableState.cancelled;

  void note(String text) => history.add(PlanNote.today(text));

  Json toJson() {
    final out = {
      ...rest,
      'id': id,
      'name': name,
      'owner': owner,
      'reviewer': reviewer,
      'weight': weight,
      'required': required,
      'state': state.code,
      'version': version,
      'approvals': [
        for (final a in approvals) {'by': a.by, 'at': a.at},
      ],
      'evidence': [for (final e in evidence) e.toJson()],
      'history': [for (final h in history) h.toJson()],
    };
    if (reviewers.isEmpty) {
      out.remove('reviewers');
    } else {
      out['reviewers'] = [...reviewers];
    }
    // A timestamp the server wrote stays as it was unless the day moved.
    void day(String key, DateTime? value) {
      if (parseDay(rest[key]) != value) out.put(key, isoOrNull(value));
    }

    day('accepted_at', acceptedAt);
    day('submitted_at', submittedAt);
    day('due', due);
    return out
      ..put('accept', accept.isEmpty ? null : accept)
      ..put('phase', phase)
      ..put('budget', budget)
      ..put('accepted_version', acceptedVersion)
      ..put('accepted_by', acceptedBy)
      ..put('submitted_by', submittedBy)
      ..put('return_reason', returnReason.isEmpty ? null : returnReason);
  }
}

class PlanMilestone {
  PlanMilestone({
    required this.id,
    required this.name,
    this.date,
    List<String>? deliverables,
    this.mandatory = false,
    Json? rest,
  }) : deliverables = deliverables ?? [],
       rest = rest ?? {};

  factory PlanMilestone.fromJson(Json m) => PlanMilestone(
    id: jsonText(m['id']),
    name: jsonText(m['name']),
    date: parseDay(m['date']),
    deliverables: jsonTexts(m['deliverables']),
    mandatory: m['mandatory'] == true,
    rest: m,
  );

  final String id;
  String name;
  DateTime? date;

  /// Deliverable ids due by this milestone.
  List<String> deliverables;

  /// Passing its date unfinished puts the project off track at once.
  final bool mandatory;
  final Json rest;

  Json toJson() => {
    ...rest,
    'id': id,
    'name': name,
    'date': isoOrNull(date),
    'deliverables': [...deliverables],
    if (mandatory || rest.containsKey('mandatory')) 'mandatory': mandatory,
  };
}
