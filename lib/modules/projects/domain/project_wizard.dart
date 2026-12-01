import 'package:intl/intl.dart';

import 'project_plan.dart';
import 'project_templates.dart';

/// Something to fix in a customised template before going on, as a catalog
/// key with its values.
typedef TemplateIssue = ({String key, Map<String, String> args});

/// The web app's checks: at least one deliverable and role, and every
/// deliverable and task named, with at least one task each.
List<TemplateIssue> templateIssues(ProjectTemplate t) => [
  if (t.deliverables.isEmpty) (key: 'need_deliverable', args: const {}),
  for (final (i, d) in t.deliverables.indexed) ...[
    if (d.name.trim().isEmpty)
      (key: 'unnamed_deliverable', args: {'n': '${i + 1}'}),
    if (d.tasks.isEmpty) (key: 'no_tasks', args: {'name': _label(d, i)}),
    for (final (j, task) in d.tasks.indexed)
      if (task.title.trim().isEmpty)
        (key: 'unnamed_task', args: {'n': '${j + 1}', 'name': _label(d, i)}),
  ],
  if (t.roles.isEmpty) (key: 'need_role', args: const {}),
];

String _label(TemplateDeliverable d, int i) =>
    d.name.trim().isEmpty ? '#${i + 1}' : d.name.trim();

/// Who does what on a new project, and from when.
class PlanInputs {
  const PlanInputs({
    required this.owner,
    required this.accept,
    required this.start,
    this.outcome = '',
    this.roles = const {},
    this.due,
    this.activityName = '',
  });

  /// Person ids: the owner, who accepts the work, and each role's person.
  final String owner, accept;
  final Map<String, String> roles;
  final String outcome;
  final DateTime start;

  /// When it's needed by; it dates the last milestone.
  final DateTime? due;

  /// The template's name for the activity log; empty for a blank project.
  final String activityName;

  String personFor(String role) => roles[role] ?? owner;
}

/// One scheduled task in a preview.
typedef ScheduledTask = ({String deliverable, DateTime start, DateTime end});

/// A new project's plan in the API's shape, with its schedule.
class BuiltPlan {
  const BuiltPlan({
    required this.plan,
    required this.start,
    required this.finish,
    required this.deliverableDates,
    required this.milestones,
  });

  /// The plan to save with `update-plan`.
  final Map<String, dynamic> plan;
  final DateTime start, finish;

  /// Each deliverable's first start and last finish, by template key.
  final Map<String, ({DateTime start, DateTime end})> deliverableDates;
  final List<({String name, DateTime? date})> milestones;

  int get workingDays => workingDaysBetween(start, finish) + 1;
  int get deliverableCount => (plan['deliverables'] as List).length;
  int get taskCount => (plan['tasks'] as List).length;

  /// Working days the plan runs past [due], or 0.
  int lateBy(DateTime? due) =>
      due == null || !finish.isAfter(due) ? 0 : workingDaysBetween(due, finish);
}

final _day = DateFormat('yyyy-MM-dd');

/// Builds the plan the web app builds from a template: each deliverable's
/// tasks run one after another, a deliverable starts when those it waits
/// for finish, and milestones come from the deliverables that mark one.
BuiltPlan buildPlan(
  ProjectTemplate t,
  PlanInputs input, {
  required String Function(String prefix) newId,
  DateTime? now,
  bool draft = false,
}) {
  final start = addWorkingDays(input.start, 0);
  final ends = <String, DateTime>{};
  final lastTask = <String, String>{};
  final deliverables = <Map<String, dynamic>>[];
  final tasks = <Map<String, dynamic>>[];
  final ids = <String, String>{};
  final dates = <String, ({DateTime start, DateTime end})>{};
  for (final d in t.deliverables) {
    final id = ids[d.key] = newId('d');
    final owner = input.personFor(d.role);
    final made = <({String id, DateTime end})>[];
    for (final (i, task) in d.tasks.indexed) {
      final deps = <String>[];
      final waits = <DateTime>[];
      final within = task.deps ?? (i > 0 ? [i - 1] : const <int>[]);
      for (final j in within) {
        if (j < made.length) {
          deps.add(made[j].id);
          waits.add(made[j].end);
        }
      }
      if (i == 0 || (task.deps != null && task.deps!.isEmpty)) {
        for (final key in d.after) {
          if (lastTask[key] case final dep?) {
            deps.add(dep);
            waits.add(ends[key]!);
          }
        }
      }
      var begin = start;
      for (final w in waits) {
        final next = addWorkingDays(w, 1);
        if (next.isAfter(begin)) begin = next;
      }
      final end = addWorkingDays(
        begin,
        (task.duration < 1 ? 1 : task.duration) - 1,
      );
      final taskId = newId('t');
      made.add((id: taskId, end: end));
      tasks.add({
        'id': taskId,
        'title': task.title.trim(),
        'deliverable': id,
        'owner': owner,
        'duration': task.duration < 1 ? 1 : task.duration,
        'effort': task.effort,
        'start': _day.format(begin),
        'state': 'todo',
        'deps': [
          for (final dep in deps) {'id': dep, 'type': 'FS', 'lag': 0},
        ],
        'checklist': [],
        'comments': [],
        'history': [],
      });
      final range = dates[d.key];
      dates[d.key] = (
        start: range == null || begin.isBefore(range.start)
            ? begin
            : range.start,
        end: range == null || end.isAfter(range.end) ? end : range.end,
      );
    }
    if (made.isNotEmpty) {
      lastTask[d.key] = made.last.id;
      ends[d.key] = made
          .map((m) => m.end)
          .reduce((a, b) => a.isAfter(b) ? a : b);
    }
    deliverables.add({
      'id': id,
      'key': d.key,
      'name': d.name.trim(),
      'phase': d.phase,
      'owner': owner,
      'reviewer': input.accept,
      'accept': d.accept.trim(),
      'weight': d.budget == null ? 1 : d.budget! / 1e6,
      'required': true,
      'budget': d.budget,
      'state': 'not_started',
      'version': 1,
      'evidence': [],
      'history': [],
      'due': ends[d.key] == null ? null : _day.format(ends[d.key]!),
    });
  }
  final milestones = <Map<String, dynamic>>[
    for (final d in t.deliverables)
      if (d.milestone case final name? when name.trim().isNotEmpty)
        {
          'id': newId('m'),
          'name': name.trim(),
          'date': ends[d.key] == null ? null : _day.format(ends[d.key]!),
          'deliverables': [ids[d.key]],
          'mandatory': false,
        },
  ];
  if (milestones.isEmpty && t.deliverables.isNotEmpty) {
    final last = t.deliverables.last;
    milestones.add({
      'id': newId('m'),
      'name': 'Outcome delivered',
      'date': ends[last.key] == null ? null : _day.format(ends[last.key]!),
      'deliverables': [ids[last.key]],
      'mandatory': false,
    });
  }
  if (input.due case final due? when milestones.isNotEmpty) {
    milestones.last['date'] = _day.format(due);
  }
  final finish = ends.values.fold(start, (a, b) => b.isAfter(a) ? b : a);
  final at = (now ?? DateTime.now()).toUtc().toIso8601String();
  final budget = t.budget ?? 0;
  final plan = <String, dynamic>{
    'version': 1,
    'mode': t.mode,
    'outcome': input.outcome.trim(),
    'brief': input.outcome.trim(),
    'accept_owner': input.accept,
    'start': _day.format(start),
    'template': t.blank ? null : t.key,
    'draft': draft,
    'closed': false,
    'closed_at': null,
    'closeout': null,
    'migrated': false,
    'demo': false,
    'review_days': 7,
    'override': null,
    'deliverables': deliverables,
    'tasks': tasks,
    'milestones': milestones,
    'baselines': [],
    'risks': [
      for (final r in t.risks)
        if (r.title.trim().isNotEmpty)
          {
            'id': newId('r'),
            'type': 'Risk',
            'title': r.title.trim(),
            'owner': input.owner,
            'impact': 'Medium',
            'likelihood': 'Medium',
            'next': r.next.trim(),
            'opened': _day.format(now ?? DateTime.now()),
            'status': 'open',
          },
    ],
    'changes': [],
    'gates': [],
    'decisions': [],
    'budget': {
      'cap': budget,
      'remaining': budget,
      'revenue': null,
      'revenue_basis': null,
      'entries': [],
    },
    'cost_baseline': null,
    'benefits': [],
    'bookings': [],
    'files': [],
    'snapshots': [],
    'runs': [],
    'automations': {for (final a in t.automations) a: true},
    'activity': [
      {
        'at': at,
        'who': input.owner,
        'text': input.activityName.isEmpty
            ? 'Project created'
            : 'Created from the “${input.activityName}” template',
      },
    ],
  };
  return BuiltPlan(
    plan: plan,
    start: start,
    finish: finish,
    deliverableDates: dates,
    milestones: [
      for (final m in milestones)
        (
          name: m['name'] as String,
          date: DateTime.tryParse(m['date'] as String? ?? ''),
        ),
    ],
  );
}
