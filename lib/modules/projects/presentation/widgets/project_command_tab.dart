import '../../domain/project_capacity.dart';
import 'project_overview_tab.dart' show exposureColor;
import 'project_promise_map.dart';
import 'project_tabs.dart';
import 'project_task_sheet.dart';
import 'project_ui.dart';
import 'project_workload.dart' show plansWith;

typedef _Exception = ({
  IconData icon,
  Color color,
  String title,
  String body,
  String action,
  VoidCallback run,
});

/// What is off plan, the decisions people wait for, and which promises are
/// threatened.
class ProjectCommandTab extends ConsumerWidget {
  const ProjectCommandTab(this.project, {super.key, required this.onTab});
  final ProjectDetail project;
  final ValueChanged<ProjectTab> onTab;

  List<_Exception> _exceptions(BuildContext context, WidgetRef ref) {
    final (p, plan) = (project, project.plan);
    final m = p.budget;
    final capacity = ref.watch(projectCapacityProvider).value;
    final plans = plansWith(p, capacity?.plans ?? const []);
    return [
      for (final ms in plan.milestones)
        if (plan.milestoneSlip(ms, p.schedule) case final days when days > 0)
          (
            icon: TmsIcons.calendar,
            color: days > 5 ? DesignColor.red : DesignColor.amber,
            title: context.tr(
              'project.cc.threat',
              namedArgs: {'name': ms.name},
            ),
            body: context.plural(
              'project.cc.threat_body',
              days,
              namedArgs: {
                'f': projectDay(
                  context,
                  plan.milestoneForecast(ms, p.schedule),
                ),
                'ref': projectDay(context, plan.milestoneReference(ms)),
              },
            ),
            action: context.tr('project.cc.rescue'),
            run: () => onTab(ProjectTab.analytics),
          ),
      if (p.can.seeMoney)
        if (exposureColor(m.exposure) case final color?)
          (
            icon: TmsIcons.card,
            color: color,
            title: context.tr(
              'project.cc.exposure',
              namedArgs: {'pct': percentText(context, m.exposure)},
            ),
            body: context.tr(
              'project.forecast_of',
              namedArgs: {
                'f': naira(context, m.forecast),
                'b': naira(context, m.budget),
              },
            ),
            action: context.tr('project.cc.see_money'),
            run: () => onTab(ProjectTab.commercials),
          ),
      for (final t in plan.tasks)
        if (t.state == PlanTaskState.blocked)
          (
            icon: TmsIcons.blocked,
            color: DesignColor.red,
            title: context.tr(
              'project.pa.blocked',
              namedArgs: {'name': t.title},
            ),
            body: t.blocker?.reason ?? '',
            action: context.tr('project.open'),
            run: () => showPlanTask(context, ref, p.id, t.id),
          ),
      for (final who in {
        for (final t in plan.tasks)
          if (t.open && t.owner.isNotEmpty) t.owner,
      })
        for (final week in comingWeeks(2))
          if (weekLoad(who, week, plans, capacity?.leave ?? const [])
              case final load when load.share > 1)
            (
              icon: TmsIcons.person,
              color: DesignColor.amber,
              title: context.tr(
                'project.cc.over',
                namedArgs: {
                  'name': p.firstName(who),
                  'date': projectShortDay(context, week),
                },
              ),
              body: context.tr(
                'project.hours_of',
                namedArgs: {
                  'h': '${load.hours.round()}',
                  'cap': '${load.capacity}',
                },
              ),
              action: context.tr('project.cc.see_workload'),
              run: () => onTab(ProjectTab.people),
            ),
    ];
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final exceptions = _exceptions(context, ref);
    final waiting = [
      for (final d in project.plan.decisions)
        if (!d.decided) d,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: DesignSpace.item,
      children: [
        ProjectCard(
          title: context.tr('project.needs_attention'),
          spacing: 14,
          children: [
            DesignLabel(
              exceptions.isEmpty
                  ? context.tr('project.cc.all_good')
                  : context.plural('project.cc.exceptions', exceptions.length),
            ),
            for (final e in exceptions)
              Row(
                spacing: 10,
                children: [
                  Icon(e.icon, size: 20, color: e.color),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 2,
                      children: [
                        Text(
                          e.title,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        if (e.body.isNotEmpty) DesignLabel(e.body),
                        const SizedBox(height: 4),
                        KitMiniButton(e.action, onPressed: e.run),
                      ],
                    ),
                  ),
                ],
              ),
          ],
        ),
        ProjectCard(
          title: context.tr('project.cc.clock'),
          spacing: 18,
          children: [
            if (waiting.isEmpty)
              DesignLabel(context.tr('project.cc.no_decisions')),
            for (final d in waiting)
              _DecisionClock(
                project,
                d,
                onDecide: () => onTab(ProjectTab.governance),
              ),
          ],
        ),
        PromiseMap(project),
      ],
    );
  }
}

class _DecisionClock extends StatelessWidget {
  const _DecisionClock(this.project, this.decision, {required this.onDecide});
  final ProjectDetail project;
  final ProjectDecision decision;
  final VoidCallback onDecide;

  @override
  Widget build(BuildContext context) {
    final d = decision;
    final now = today();
    final left = d.requiredBy == null ? null : workDiff(now, d.requiredBy!);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 8,
      children: [
        Text(d.title, style: const TextStyle(fontWeight: FontWeight.w600)),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 10,
          children: [
            for (final (value, label, color) in [
              (
                '${workDiff(d.requested ?? now, now)}',
                context.tr('project.cc.waiting'),
                DesignColor.amber,
              ),
              (
                left == null ? '—' : '$left',
                context.tr(
                  'project.cc.until',
                  namedArgs: {'date': projectShortDay(context, d.requiredBy)},
                ),
                (left ?? 9) <= 1 ? DesignColor.red : context.foreground,
              ),
            ])
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      value,
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        color: color,
                      ),
                    ),
                    DesignLabel(label),
                  ],
                ),
              ),
          ],
        ),
        if (d.affects.isNotEmpty)
          DesignLabel(
            context.tr(
              'project.cc.affects',
              namedArgs: {'list': d.affects.join(', ')},
            ),
          ),
        DesignLabel(
          (d.dailyCost ?? 0) == 0
              ? context.tr('project.cc.no_delay_cost')
              : context.tr(
                  'project.cc.delay_cost',
                  namedArgs: {'n': naira(context, d.dailyCost)},
                ),
        ),
        if (project.can.decide)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: KitMiniButton(
              context.tr('project.cc.decide_now'),
              primary: true,
              onPressed: onDecide,
            ),
          ),
      ],
    );
  }
}
