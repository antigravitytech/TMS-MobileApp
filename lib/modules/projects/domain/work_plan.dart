import 'project_plan.dart' show newPlanId;
import 'project_templates.dart';

/// Pure helpers behind the new project's work plan: turning a list into a
/// plan, keeping the order right and sharing out the work.

TemplateTask newTemplateTask([String title = '', int duration = 1]) =>
    TemplateTask(title, duration, duration * 6, uid: newPlanId('k'));

TemplateDeliverable newTemplateDeliverable({
  String name = '',
  List<TemplateTask>? tasks,
  List<String> after = const [],
  String? phase,
}) => TemplateDeliverable(
  key: newPlanId('k'),
  name: name,
  role: 'Owner',
  accept: '',
  phase: phase,
  after: after,
  tasks: tasks ?? [newTemplateTask()],
);

extension WorkPlan on ProjectTemplate {
  /// A copy to work on: every task gets a key that survives reordering.
  ProjectTemplate toEdit() => copyWith(
    deliverables: [
      for (final d in deliverables)
        d.copyWith(
          tasks: [
            for (final t in d.tasks)
              t.uid.isEmpty ? t.copyWith(uid: newPlanId('k')) : t,
          ],
        ),
    ],
  );

  /// What is kept as a template: the work, without the people given to it.
  ProjectTemplate asTemplate() => copyWith(
    roles: const ['Owner'],
    deliverables: [
      for (final d in deliverables)
        d.copyWith(
          role: 'Owner',
          owner: () => null,
          tasks: [
            for (final t in d.tasks) t.copyWith(owner: () => null, uid: ''),
          ],
        ),
    ],
  );

  /// The same work at a level: what that level doesn't offer is left out of
  /// the project, never out of the draft.
  ProjectTemplate atLevel(String mode) {
    final level = modeLevel(mode);
    return withMode(mode).copyWith(
      budget: () => level >= 1 ? budget : null,
      risks: [
        if (level >= 1)
          for (final r in risks)
            if (r.title.trim().isNotEmpty) r,
      ],
      deliverables: [
        for (final d in deliverables)
          d.copyWith(
            phase: () => level >= 1 ? d.phase : null,
            budget: () => level >= 2 ? d.budget : null,
            milestone: () => switch (d.milestone?.trim()) {
              final name? when name.isNotEmpty => name,
              _ => null,
            },
          ),
      ],
    );
  }

  /// Everyone's name on their work. Tasks given to nobody go to whoever is
  /// responsible for that deliverable.
  ProjectTemplate withPeople(String owner, Iterable<String> team) => copyWith(
    deliverables: [
      for (final raw in deliverables)
        () {
          final lead = leadOf(raw, owner, team);
          return raw.copyWith(
            owner: () => lead,
            tasks: [
              for (final t in raw.tasks)
                t.copyWith(
                  owner: () => team.contains(t.owner) ? t.owner : lead,
                ),
            ],
          );
        }(),
    ],
  );

  /// How many tasks [who] has, and for how many days.
  ({int count, int days}) loadOf(String who) {
    final mine = [
      for (final d in deliverables)
        for (final t in d.tasks)
          if (t.owner == who) t,
    ];
    return (count: mine.length, days: mine.fold(0, (n, t) => n + t.duration));
  }

  /// Gives tasks to the least busy person each time: the ones nobody has,
  /// or all of them when every task is taken.
  ProjectTemplate shareOut(List<String> people) {
    if (people.isEmpty) return this;
    final plan = toEdit();
    final all = [for (final d in plan.deliverables) ...d.tasks];
    final free = [
      for (final t in all)
        if (!people.contains(t.owner)) t,
    ];
    final days = {
      for (final p in people) p: free.isEmpty ? 0 : plan.loadOf(p).days,
    };
    final todo = (free.isEmpty ? all : free).indexed.toList()
      // Longest first; equal ones keep their order.
      ..sort(
        (a, b) => a.$2.duration == b.$2.duration
            ? a.$1.compareTo(b.$1)
            : b.$2.duration.compareTo(a.$2.duration),
      );
    final given = <String, String>{};
    for (final (_, t) in todo) {
      final who = people.reduce((a, b) => days[b]! < days[a]! ? b : a);
      given[t.uid] = who;
      days[who] = days[who]! + t.duration;
    }
    return plan.copyWith(
      deliverables: [
        for (final d in plan.deliverables)
          d.copyWith(
            tasks: [
              for (final t in d.tasks)
                t.copyWith(owner: () => given[t.uid] ?? t.owner),
            ],
          ),
      ],
    );
  }
}

/// Who is responsible for a deliverable: the person chosen, else whoever
/// has most of its tasks, else [fallback]. People not on [team] don't count.
String leadOf(TemplateDeliverable d, String fallback, Iterable<String> team) {
  if (d.owner case final owner? when team.contains(owner)) return owner;
  final days = <String, int>{};
  for (final t in d.tasks) {
    if (t.owner case final owner? when team.contains(owner)) {
      days[owner] = (days[owner] ?? 0) + t.duration;
    }
  }
  return days.isEmpty
      ? fallback
      : days.entries.reduce((a, b) => b.value > a.value ? b : a).key;
}

/// Something to fix before the project can be created, as a catalog key
/// with its values.
typedef TemplateIssue = ({String key, Map<String, String> args});

/// At least one deliverable, and every deliverable and task named, with at
/// least one task each.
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
];

String _label(TemplateDeliverable d, int i) =>
    d.name.trim().isEmpty ? '#${i + 1}' : d.name.trim();

/// Tasks in a new order. "Waits for" follows the tasks, and a task never
/// waits for one that now comes later.
List<TemplateTask> reorderTasks(
  List<TemplateTask> before,
  List<TemplateTask> after,
) => [
  for (final (i, t) in after.indexed)
    if (t.deps case final waits? when waits.isNotEmpty)
      () {
        final deps = [
          for (final old in waits)
            if (old >= 0 && old < before.length)
              if (after.indexWhere((y) => y.uid == before[old].uid) case final j
                  when j >= 0 && j < i)
                j,
        ];
        return t.copyWith(deps: () => deps.isNotEmpty || i == 0 ? deps : null);
      }()
    else
      t,
];

/// Deliverables in a new order, or with one gone. A plain chain stays a
/// chain; otherwise only impossible waits are dropped.
List<TemplateDeliverable> relink(
  List<TemplateDeliverable> before,
  List<TemplateDeliverable> after,
) {
  final chain =
      before.length > 1 &&
      before.indexed.every(
        (e) => e.$1 == 0
            ? e.$2.after.isEmpty
            : e.$2.after.length == 1 && e.$2.after[0] == before[e.$1 - 1].key,
      );
  return [
    for (final (i, d) in after.indexed)
      d.copyWith(
        after: chain
            ? [if (i > 0) after[i - 1].key]
            : [
                for (final k in d.after)
                  if (after.take(i).any((y) => y.key == k)) k,
              ],
      ),
  ];
}

/// Whether a deliverable's tasks run one after another, all at once, or
/// some of each.
enum TaskFlow { line, together, mixed }

TaskFlow flowOf(TemplateDeliverable d) {
  final rest = d.tasks.skip(1).indexed;
  bool follows((int, TemplateTask) e) => switch (e.$2.deps) {
    null => true,
    final deps => deps.length == 1 && deps[0] == e.$1,
  };
  if (rest.every(follows)) return TaskFlow.line;
  return rest.every((e) => e.$2.deps?.isEmpty ?? false)
      ? TaskFlow.together
      : TaskFlow.mixed;
}

final _bullet = RegExp(r'^(?:[-*•–—]|\d+[.)]|\[[ xX]?\])\s+');
final _days = RegExp(
  r'[\s(,–-]+(\d{1,3})\s*(?:d|days?)\)?$',
  caseSensitive: false,
);
final _heading = RegExp(r'^#+\s*');

String _cut(String s) => s.length > 200 ? s.substring(0, 200) : s;

/// One task per line. A line that ends with ":" (or starts with "#", or has
/// indented lines under it) is a deliverable. "3 days" or "3d" at the end
/// of a line sets how long it takes.
List<TemplateDeliverable> parseWorkList(String text, String fallbackName) {
  final lines = [
    for (final raw in text.split('\n'))
      (
        indent: RegExp(
          r'^\s*',
        ).firstMatch(raw)![0]!.replaceAll('\t', '  ').length,
        body: raw.trim().replaceFirst(_bullet, ''),
      ),
  ].where((l) => l.body.isNotEmpty).toList();
  final out = <TemplateDeliverable>[];
  void add(String name) => out.add(
    newTemplateDeliverable(
      name: _cut(name),
      tasks: [],
      after: [if (out.isNotEmpty) out.last.key],
    ),
  );
  for (final (i, l) in lines.indexed) {
    final under =
        l.indent == 0 && i + 1 < lines.length && lines[i + 1].indent > 0;
    if (l.body.endsWith(':') || _heading.hasMatch(l.body) || under) {
      add(
        l.body
            .replaceFirst(_heading, '')
            .replaceFirst(RegExp(r':$'), '')
            .trim(),
      );
      continue;
    }
    if (out.isEmpty) add(fallbackName);
    final days = int.tryParse(_days.firstMatch(l.body)?[1] ?? '') ?? 1;
    final title = _cut(l.body.replaceFirst(_days, '').trim());
    out.last.tasks.add(
      newTemplateTask(title.isEmpty ? l.body : title, days.clamp(1, 250)),
    );
  }
  for (final d in out) {
    if (d.tasks.isEmpty) d.tasks.add(newTemplateTask(d.name));
  }
  return out;
}

ProjectTemplate planFromList(List<TemplateDeliverable> list) =>
    blankTemplate.copyWith(deliverables: list);
