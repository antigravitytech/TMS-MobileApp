import 'project_plan.dart';
import 'project_templates.dart';

/// Turns a live plan back into a template: done work and dates are dropped,
/// the structure is kept. [roleOf] names the role of each owner.
ProjectTemplate planToTemplate(
  ProjectPlan p,
  String name,
  String Function(String userId) roleOf,
) {
  final keys = {for (final (i, d) in p.deliverables.indexed) d.id: 'd${i + 1}'};
  final roles = {for (final d in p.deliverables) roleOf(d.owner)};
  return ProjectTemplate(
    id: 'from-plan',
    key: 'from-plan',
    name: name,
    purpose: p.outcome,
    mode: p.mode,
    icon: 'LayoutTemplate',
    custom: true,
    roles: roles.isEmpty ? const ['Owner'] : [...roles],
    budget: p.budget.cap == 0 ? null : p.budget.cap,
    deliverables: [
      for (final d in p.deliverables)
        if (!d.cancelled) _asTemplate(p, d, keys, roleOf),
    ],
    risks: [for (final r in p.risks) TemplateRisk(r.title, r.next)],
    automations: [
      for (final MapEntry(:key, :value) in p.automations.entries)
        if (value) key,
    ],
  );
}

TemplateDeliverable _asTemplate(
  ProjectPlan p,
  Deliverable d,
  Map<String, String> keys,
  String Function(String userId) roleOf,
) {
  final tasks = p.tasksOf(d.id);
  final before = {
    if (tasks.isNotEmpty)
      for (final link in tasks.first.deps)
        if (p.task(link.id)?.deliverable case final id? when id != d.id)
          ?keys[id],
  };
  return TemplateDeliverable(
    key: keys[d.id]!,
    name: d.name,
    phase: d.phase,
    role: roleOf(d.owner),
    after: [...before],
    milestone: p.milestones
        .where((m) => m.deliverables.contains(d.id))
        .firstOrNull
        ?.name,
    accept: d.accept,
    budget: d.budget,
    tasks: tasks.isEmpty
        ? [TemplateTask(d.name, 1, 4)]
        : [
            for (final (i, t) in tasks.indexed)
              () {
                final deps = [
                  for (final link in t.deps)
                    if (tasks.indexWhere((x) => x.id == link.id) case final j
                        when j >= 0 && j < i)
                      j,
                ];
                final plain =
                    i == 0 || (deps.length == 1 && deps.single == i - 1);
                return TemplateTask(
                  t.title,
                  t.duration,
                  (t.effort ?? 0).round(),
                  deps: plain ? null : deps,
                );
              }(),
          ],
  );
}
