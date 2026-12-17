import 'plan_schedule.dart';
import 'project_plan.dart';
import 'project_roles.dart';
import 'project_templates.dart';
import 'work_calendar.dart';

export 'work_plan.dart' show TemplateIssue, templateIssues;

/// Who does what on a new project, and from when.
class PlanInputs {
  const PlanInputs({
    required this.owner,
    required this.accept,
    required this.start,
    this.confirmers = const [],
    this.everyone = false,
    this.managers = const [],
    this.outcome = '',
    this.roles = const {},
    this.due,
    this.activityName = '',
  });

  /// Person ids: the owner, who accepts the work, and each role's person.
  final String owner, accept;

  /// Everyone who confirms the work, and whether all of them must.
  final List<String> confirmers;
  final bool everyone;

  /// Every project manager, so nobody is asked to review their own work.
  final List<String> managers;
  final Map<String, String> roles;
  final String outcome;
  final DateTime start;

  /// When it's needed by; it dates the last milestone.
  final DateTime? due;

  /// The template's name for the activity log; empty for a blank project.
  final String activityName;
}

/// A new project's plan with its schedule.
class BuiltPlan {
  BuiltPlan(this.document, this.schedule);

  final ProjectPlan document;
  final PlanSchedule schedule;

  /// The plan to save with `update-plan`.
  late final Json plan = document.toSave(schedule);
  DateTime get start => document.start;
  DateTime get finish => schedule.finish ?? document.start;

  /// Each deliverable's first start and last finish, by template key.
  late final Map<String, ({DateTime start, DateTime end})> deliverableDates = {
    for (final d in document.deliverables)
      if ([for (final t in document.tasksOf(d.id)) ?schedule[t.id]]
          case final slots when slots.isNotEmpty)
        '${d.rest['key']}': (
          start: slots
              .map((s) => s.start)
              .reduce((a, b) => b.isBefore(a) ? b : a),
          end: slots.map((s) => s.end).reduce(laterOf),
        ),
  };
  List<({String name, DateTime? date})> get milestones => [
    for (final m in document.milestones) (name: m.name, date: m.date),
  ];

  int get workingDays => workDiff(start, finish) + 1;
  int get deliverableCount => document.deliverables.length;
  int get taskCount => document.tasks.length;

  /// Working days the plan runs past [due], or 0.
  int lateBy(DateTime? due) =>
      due == null || !finish.isAfter(due) ? 0 : workingDaysBetween(due, finish);
}

/// Builds the plan the web app builds from a template: a deliverable's tasks
/// run one after another unless they say otherwise, a deliverable starts
/// when those it waits for finish, and milestones come from the deliverables
/// that mark one.
BuiltPlan buildPlan(
  ProjectTemplate t,
  PlanInputs input, {
  required String Function(String prefix) newId,
  bool draft = false,
}) {
  final start = nextWorkDay(input.start);
  final confirmers = input.confirmers.isEmpty
      ? [input.accept]
      : input.confirmers;
  final p = ProjectPlan(
    mode: t.mode,
    outcome: input.outcome.trim(),
    brief: input.outcome.trim(),
    acceptOwner: confirmers.first,
    acceptOwners: input.confirmers.isEmpty ? null : [...confirmers],
    acceptRule: input.confirmers.isEmpty
        ? null
        : input.everyone
        ? 'all'
        : 'any',
    start: start,
    draft: draft,
    budget: PlanBudget(cap: t.budget ?? 0),
    automations: {for (final a in t.automations) a: true},
    rest: {'template': t.custom ? t.id : t.key, 'demo': false},
  );
  final lastTask = <String, String>{};
  for (final from in t.deliverables) {
    final owner = from.owner ?? input.roles[from.role] ?? input.owner;
    final d = Deliverable(
      id: newId('d'),
      name: from.name.trim(),
      phase: from.phase,
      owner: owner,
      reviewer:
          pickReviewer(owner, p.acceptOwner, [
            ...p.acceptOwners,
            ...input.managers,
            input.owner,
          ]) ??
          p.acceptOwner,
      accept: from.accept.trim(),
      weight: (from.budget ?? 0) == 0 ? 1 : from.budget! / 1e6,
      budget: from.budget,
      rest: {'key': from.key},
    );
    p.deliverables.add(d);
    final ids = <String>[];
    for (final (i, task) in from.tasks.indexed) {
      final within = task.deps ?? [if (i > 0) i - 1];
      final id = newId('t');
      p.tasks.add(
        PlanTask(
          id: id,
          title: task.title.trim(),
          deliverable: d.id,
          owner: task.owner ?? owner,
          duration: task.duration < 1 ? 1 : task.duration,
          effort: task.effort.toDouble(),
          start: start,
          deps: [
            for (final j in within)
              if (j >= 0 && j < ids.length) waitFor(ids[j]),
            if (i == 0 || (task.deps?.isEmpty ?? false))
              for (final key in from.after)
                if (lastTask[key] case final before?) waitFor(before),
          ],
        ),
      );
      ids.add(id);
    }
    if (ids.isNotEmpty) lastTask[from.key] = ids.last;
  }
  // Deadlines come from the schedule as it really runs: work can't start
  // before today, so a start in the past gives no deadline in the past.
  final schedule = PlanSchedule.of(p);
  for (final d in p.deliverables) {
    d.due = p.deliverableForecast(d, schedule);
  }
  PlanMilestone milestone(String name, Deliverable d) => PlanMilestone(
    id: newId('m'),
    name: name,
    date: d.due,
    deliverables: [d.id],
  );
  for (final (i, from) in t.deliverables.indexed) {
    final name = from.milestone?.trim() ?? '';
    if (name.isNotEmpty) p.milestones.add(milestone(name, p.deliverables[i]));
  }
  if (p.milestones.isEmpty && p.deliverables.isNotEmpty) {
    p.milestones.add(milestone('Outcome delivered', p.deliverables.last));
  }
  if (input.due case final due? when p.milestones.isNotEmpty) {
    p.milestones.last.date = dayOf(due);
  }
  for (final r in t.risks) {
    if (r.title.trim().isEmpty) continue;
    p.risks.add(
      ProjectRisk(
        id: newId('r'),
        title: r.title.trim(),
        owner: input.owner,
        next: r.next.trim(),
        opened: today(),
      ),
    );
  }
  p.log(
    input.owner,
    input.activityName.isEmpty
        ? 'Project created'
        : 'Created from the “${input.activityName}” template',
  );
  return BuiltPlan(p, schedule);
}
