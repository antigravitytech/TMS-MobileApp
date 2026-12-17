import '../../domain/project_automations.dart';
import 'new_project_deliverable.dart' show budgetOf, budgetText;
import 'new_project_ui.dart';

enum _Extra { automations, risks, budget }

/// The plan's automations, risks and budget, one at a time.
class WorkPlanExtras extends ConsumerStatefulWidget {
  const WorkPlanExtras({super.key});

  @override
  ConsumerState<WorkPlanExtras> createState() => _WorkPlanExtrasState();
}

class _WorkPlanExtrasState extends ConsumerState<WorkPlanExtras> {
  var _shown = _Extra.automations;

  @override
  Widget build(BuildContext context) {
    final d = ref.watch(newProjectProvider.select((s) => s.draft));
    final plan = d.plan!;
    final more = modeLevel(d.mode) >= 1;
    final shown = more ? _shown : _Extra.automations;
    return ProjectCard(
      title: context.tr(more ? 'project.wp.extras' : 'project.wp.automations'),
      children: [
        if (more)
          KitSegment<_Extra>(
            values: _Extra.values,
            selected: shown,
            label: (x) => context.tr(
              x == _Extra.budget ? 'project.te.budget' : 'project.wp.${x.name}',
            ),
            onChanged: (x) => setState(() => _shown = x),
          ),
        ...switch (shown) {
          _Extra.automations => _automations(d.mode, plan),
          _Extra.risks => _risks(plan),
          _Extra.budget => [
            TmsTextField(
              label: context.tr('project.te.budget'),
              hideLabel: true,
              hint: context.tr('project.no_budget'),
              initialValue: budgetText(plan.budget),
              fillColor: context.background,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              onChanged: (v) =>
                  ref.read(newProjectProvider.notifier).setBudget(budgetOf(v)),
            ),
          ],
        },
      ],
    );
  }

  List<Widget> _automations(String mode, ProjectTemplate plan) => [
    DesignLabel(context.tr('project.te.auto_hint')),
    for (final (rule, _) in projectAutomations)
      if (automationAllowed(rule, mode))
        CheckboxListTile(
          value: plan.automations.contains(rule),
          onChanged: (_) =>
              ref.read(newProjectProvider.notifier).toggleAutomation(rule),
          title: Text(
            context.tr('project.rule.$rule'),
            style: const TextStyle(fontSize: 14, height: 1.35),
          ),
          controlAffinity: ListTileControlAffinity.leading,
          contentPadding: EdgeInsets.zero,
        ),
  ];

  List<Widget> _risks(ProjectTemplate plan) {
    final n = ref.read(newProjectProvider.notifier);
    return [
      DesignLabel(context.tr('project.te.risks_hint')),
      for (final (i, r) in plan.risks.indexed)
        Column(
          // Fresh boxes when a risk above is removed.
          key: ValueKey('${plan.risks.length}-$i'),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 8,
          children: [
            TmsTextField(
              label: context.tr('project.te.risk'),
              hint: context.tr('project.te.risk_ph'),
              initialValue: r.title,
              fillColor: context.background,
              onChanged: (v) =>
                  n.updateRisk(i, TemplateRisk(v, _risk(i)?.next ?? r.next)),
            ),
            TmsTextField(
              label: context.tr('project.te.mitigation'),
              hint: context.tr('project.te.mitigation_ph'),
              initialValue: r.next,
              fillColor: context.background,
              onChanged: (v) =>
                  n.updateRisk(i, TemplateRisk(_risk(i)?.title ?? r.title, v)),
            ),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: KitMiniButton(
                context.tr('project.te.remove_risk'),
                onPressed: () => n.removeRisk(i),
              ),
            ),
          ],
        ),
      ProjectAdd(context.tr('project.te.add_risk'), n.addRisk),
    ];
  }

  TemplateRisk? _risk(int at) =>
      ref.read(newProjectProvider).draft.plan?.risks.elementAtOrNull(at);
}
