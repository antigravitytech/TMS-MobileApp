import 'dart:convert';

import 'plan_items.dart';
import 'plan_json.dart';
import 'project_controls.dart';
import 'work_calendar.dart';

export 'plan_items.dart';
export 'plan_json.dart' show Json, PlanNote, newPlanId;
export 'project_controls.dart';

/// The plan's levels of detail, least first.
const planModes = ['Simple', 'Intermediate', 'Advanced'];

int modeLevel(String mode) => planModes.indexOf(mode).clamp(0, 2);

/// An activity line: [who] is a person id, or `system`.
typedef PlanEntry = ({String at, String who, String text});

/// A manager's own judgement of the health, until [expires].
typedef HealthOverride = ({
  String status,
  String reason,
  DateTime expires,
  String by,
});

typedef Closeout = ({String lesson, String followup, String? exception});

/// A project's plan document, as the server keeps it. Changes are made to a
/// [clone] and the whole document is saved back; fields this app doesn't
/// read travel along untouched.
class ProjectPlan {
  ProjectPlan({
    this.projectId = '',
    this.version = 1,
    this.mode = 'Simple',
    this.outcome = '',
    this.brief = '',
    this.acceptOwner = '',
    List<String>? acceptOwners,
    this.acceptRule,
    DateTime? start,
    this.draft = false,
    this.closed = false,
    this.closedAt,
    this.closeout,
    this.migrated = false,
    this.reviewDays = 7,
    this.override,
    List<Deliverable>? deliverables,
    List<PlanTask>? tasks,
    List<PlanMilestone>? milestones,
    List<Baseline>? baselines,
    List<ProjectRisk>? risks,
    List<ScopeChange>? changes,
    List<StageGate>? gates,
    List<ProjectDecision>? decisions,
    PlanBudget? budget,
    this.costBaseline,
    List<Benefit>? benefits,
    List<CapacityBooking>? bookings,
    List<PlanFile>? files,
    List<PlanSnapshot>? snapshots,
    List<AutomationRun>? runs,
    Map<String, bool>? automations,
    List<PlanEntry>? activity,
    Json? rest,
  }) : start = start ?? today(),
       acceptOwners = acceptOwners ?? [],
       deliverables = deliverables ?? [],
       tasks = tasks ?? [],
       milestones = milestones ?? [],
       baselines = baselines ?? [],
       risks = risks ?? [],
       changes = changes ?? [],
       gates = gates ?? [],
       decisions = decisions ?? [],
       budget = budget ?? PlanBudget(),
       benefits = benefits ?? [],
       bookings = bookings ?? [],
       files = files ?? [],
       snapshots = snapshots ?? [],
       runs = runs ?? [],
       automations = automations ?? {},
       activity = activity ?? [],
       rest = rest ?? {};

  factory ProjectPlan.fromJson(Json r) {
    final start = parseDay(r['start']) ?? today();
    final at = isoDay(start);
    final accepts = jsonText(r['accept_owner']);
    final closeout = jsonObject(r['closeout']);
    final own = jsonObject(r['override']);
    List<T> rows<T>(Object? v, T Function(Json) read) => [
      for (final row in jsonRows(v)) read(row),
    ];
    return ProjectPlan(
      projectId: jsonText(r['project_id']),
      version: jsonNumber(r['version'])?.toInt() ?? 1,
      mode: planModes.contains(r['mode']) ? r['mode'] as String : 'Simple',
      outcome: jsonText(r['outcome']),
      brief: jsonText(r['brief'], jsonText(r['outcome'])),
      acceptOwner: accepts,
      acceptOwners: jsonTexts(r['accept_owners']),
      acceptRule: switch (r['accept_rule']) {
        'all' => 'all',
        'any' => 'any',
        _ => null,
      },
      start: start,
      draft: r['draft'] == true,
      closed: r['closed'] == true,
      closedAt: parseDay(r['closed_at']),
      closeout: closeout.isEmpty
          ? null
          : (
              lesson: jsonText(closeout['lesson']),
              followup: jsonText(closeout['followup']),
              exception: jsonMaybe(closeout['exception']),
            ),
      migrated: r['migrated'] == true,
      reviewDays: jsonNumber(r['review_days'])?.toInt() ?? 7,
      override: switch (parseDay(own['expires'])) {
        final expires? => (
          status: jsonText(own['status'], 'amber'),
          reason: jsonText(own['reason']),
          expires: expires,
          by: jsonText(own['by']),
        ),
        null => null,
      },
      deliverables: rows(
        r['deliverables'],
        (d) => Deliverable.fromJson(d, at: at, accepts: accepts),
      ),
      tasks: rows(r['tasks'], (t) => PlanTask.fromJson(t, planStart: start)),
      milestones: rows(r['milestones'], PlanMilestone.fromJson),
      baselines: rows(r['baselines'], (b) => Baseline.fromJson(b, start)),
      risks: rows(r['risks'], (k) => ProjectRisk.fromJson(k, start)),
      changes: rows(r['changes'], (c) => ScopeChange.fromJson(c, start)),
      gates: rows(r['gates'], StageGate.fromJson),
      decisions: rows(r['decisions'], ProjectDecision.fromJson),
      budget: PlanBudget.fromJson(jsonObject(r['budget']), start),
      costBaseline: CostBaseline.fromJson(r['cost_baseline'], start),
      benefits: rows(r['benefits'], Benefit.new),
      bookings: rows(r['bookings'], CapacityBooking.fromJson),
      files: rows(r['files'] ?? r['documents'], PlanFile.new),
      snapshots: rows(r['snapshots'], PlanSnapshot.new),
      runs: rows(r['runs'], AutomationRun.fromJson),
      automations: _automations(r['automations']),
      activity: rows(
        r['activity'],
        (a) => (
          at: jsonText(a['at'], DateTime.now().toUtc().toIso8601String()),
          who: jsonText(a['who'] ?? a['by'] ?? a['user']),
          text: jsonText(
            a['text'] ?? a['narrative'] ?? a['message'] ?? a['what'],
          ),
        ),
      ),
      rest: r,
    );
  }

  /// The server lists the rules that are on; older rows say which are off.
  static Map<String, bool> _automations(Object? v) => switch (v) {
    final List<dynamic> list => {
      for (final a in list)
        if (a is String)
          a: true
        else if (a is Map)
          ?jsonMaybe(a['key'] ?? a['id'] ?? a['name']): a['enabled'] != false,
    },
    final Map<dynamic, dynamic> map => {
      for (final MapEntry(:key, :value) in map.entries) '$key': value == true,
    },
    _ => {},
  };

  final String projectId;

  /// The version the next save is based on.
  int version;
  String mode, outcome, brief, acceptOwner;

  /// Who confirms the work, when more than one person may.
  List<String> acceptOwners;

  /// `any` one of them is enough, or `all` must accept.
  String? acceptRule;
  DateTime start;
  bool draft, closed;
  DateTime? closedAt;
  Closeout? closeout;
  final bool migrated;

  /// Days without an update before the health can't be trusted.
  final int reviewDays;
  HealthOverride? override;
  final List<Deliverable> deliverables;
  List<PlanTask> tasks;
  final List<PlanMilestone> milestones;
  final List<Baseline> baselines;
  final List<ProjectRisk> risks;
  final List<ScopeChange> changes;
  final List<StageGate> gates;
  final List<ProjectDecision> decisions;
  final PlanBudget budget;
  final CostBaseline? costBaseline;
  final List<Benefit> benefits;
  final List<CapacityBooking> bookings;
  final List<PlanFile> files;
  final List<PlanSnapshot> snapshots;
  final List<AutomationRun> runs;

  /// Whether each automation rule is switched on.
  final Map<String, bool> automations;

  /// Newest first.
  final List<PlanEntry> activity;
  final Json rest;

  bool get simple => mode == 'Simple';
  bool get advanced => mode == 'Advanced';

  Deliverable? deliverable(String? id) =>
      deliverables.where((d) => d.id == id).firstOrNull;
  PlanTask? task(String? id) => tasks.where((t) => t.id == id).firstOrNull;

  /// Tasks under deliverable [id] that weren't cancelled.
  List<PlanTask> tasksOf(String id) => [
    for (final t in tasks)
      if (t.deliverable == id && t.state != PlanTaskState.cancelled) t,
  ];

  void log(String who, String text) => activity.insert(0, (
    at: DateTime.now().toUtc().toIso8601String(),
    who: who,
    text: text,
  ));

  /// A deep copy to change.
  ProjectPlan clone() =>
      ProjectPlan.fromJson(jsonDecode(jsonEncode(toJson())) as Json);

  /// The document. [wire] also shapes the lists the way `update-plan`
  /// stores them: only the rules that are on, and files as documents.
  Json toJson({bool wire = false}) {
    final kept = [for (final f in files) f.toJson()];
    return {
        ...rest,
        'project_id': projectId,
        'version': version,
        'mode': mode,
        'outcome': outcome,
        'brief': brief,
        'accept_owner': acceptOwner,
        'start': isoDay(start),
        'draft': draft,
        'closed': closed,
        'closed_at': isoOrNull(closedAt),
        'closeout': switch (closeout) {
          final c? => {
            ...jsonObject(rest['closeout']),
            'lesson': c.lesson,
            'followup': c.followup,
            'exception': c.exception,
          },
          null => null,
        },
        'migrated': migrated,
        'review_days': reviewDays,
        'override': switch (override) {
          final o? => {
            'status': o.status,
            'reason': o.reason,
            'expires': isoDay(o.expires),
            'by': o.by,
          },
          null => null,
        },
        'deliverables': [for (final d in deliverables) d.toJson()],
        'tasks': [for (final t in tasks) t.toJson()],
        'milestones': [for (final m in milestones) m.toJson()],
        'baselines': [for (final b in baselines) b.toJson()],
        'risks': [for (final r in risks) r.toJson()],
        'changes': [for (final c in changes) c.toJson()],
        'gates': [for (final g in gates) g.toJson()],
        'decisions': [for (final d in decisions) d.toJson()],
        'budget': budget.toJson(),
        'cost_baseline': costBaseline?.toJson(),
        'benefits': [for (final b in benefits) b.toJson()],
        'bookings': [for (final b in bookings) b.toJson()],
        'files': kept,
        if (wire || rest.containsKey('documents')) 'documents': kept,
        'snapshots': [for (final s in snapshots) s.toJson()],
        'runs': [for (final r in runs) r.toJson()],
        'automations': wire
            ? [
                for (final MapEntry(:key, :value) in automations.entries)
                  if (value) key,
              ]
            : automations,
        'activity': [
          for (final a in activity) {'at': a.at, 'who': a.who, 'text': a.text},
        ],
      }
      ..put('accept_owners', acceptOwners.isEmpty ? null : [...acceptOwners])
      ..put('accept_rule', acceptRule);
  }
}
