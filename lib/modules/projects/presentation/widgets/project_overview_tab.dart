import '../../domain/project_health.dart';
import 'project_add_forms.dart';
import 'project_deliverable_card.dart';
import 'project_deliverable_sheet.dart';
import 'project_health_sheet.dart';
import 'project_tabs.dart';
import 'project_task_sheet.dart';
import 'project_ui.dart';

part 'project_overview_parts.dart';

/// The outcome first, then how it's going and what needs someone.
class ProjectOverviewTab extends ConsumerWidget {
  const ProjectOverviewTab(this.project, {super.key, required this.onTab});
  final ProjectDetail project;
  final ValueChanged<ProjectTab> onTab;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = project;
    final plan = p.plan;
    final editable = p.can.manage && !plan.closed;
    if (plan.deliverables.isEmpty) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: DesignSpace.item,
        children: [
          DesignEmpty(
            context.tr('project.first_deliverable'),
            context.tr('project.first_deliverable_body'),
            icon: TmsIcons.deliverable,
          ),
          if (editable)
            ProjectAdd(
              context.tr('project.add_deliverable'),
              () => showAddDeliverable(context, ref, p),
            ),
          if (p.health.note case final note?)
            DesignLabel(
              context.tr(
                'project.health_now',
                namedArgs: {
                  'h': healthName(context, p.health.overall),
                  'why': reasonText(context, note),
                },
              ),
              centered: true,
            ),
        ],
      );
    }
    final actions = priorityActions(p);
    final m = p.budget;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: DesignSpace.item,
      children: [
        ProjectCard(
          spacing: 6,
          children: [
            DesignLabel(context.tr('project.outcome')),
            Text(
              plan.outcome.isEmpty
                  ? context.tr('project.no_outcome')
                  : plan.outcome,
              style: const TextStyle(
                fontSize: 16,
                height: 1.45,
                fontWeight: FontWeight.w600,
              ),
            ),
            DesignLabel(
              context.tr(
                'project.accepted_by',
                namedArgs: {'name': plan.confirmers.map(p.nameOf).join(', ')},
              ),
            ),
          ],
        ),
        _Figures(p, needs: actions.length),
        _Actions(p, actions, onTab: onTab),
        _Health(p),
        ProjectCard(
          title: context.tr('project.milestones'),
          children: [
            if (plan.milestones.isEmpty)
              DesignLabel(context.tr('project.none_yet')),
            for (final ms in plan.milestones) _MilestoneRow(p, ms),
            if (editable)
              ProjectAdd(
                context.tr('project.add_milestone'),
                () => showAddMilestone(context, ref, p),
              ),
          ],
        ),
        DesignTitle(context.tr('project.deliverables')),
        for (final d in plan.deliverables) DeliverableCard(p, d),
        if (editable)
          ProjectAdd(
            context.tr('project.add_deliverable'),
            () => showAddDeliverable(context, ref, p),
          ),
        if (m.budget != null && p.can.seeMoney)
          ProjectCard(
            title: context.tr('project.money'),
            children: [
              _MoneyLine(context.tr('project.spent'), m.actual),
              _MoneyLine(context.tr('project.budget'), m.budget),
              _MoneyLine(context.tr('project.remaining'), m.unspent),
              ProjectBar(
                m.actual / m.budget!,
                color: exposureColor(m.exposure) ?? DesignColor.purple,
              ),
              if (plan.simple && p.can.editMoney && !plan.closed)
                ProjectAdd(
                  context.tr('project.expense'),
                  () => showAddEntry(context, ref, p, EntryKind.actual),
                ),
            ],
          ),
        ProjectCard(
          title: context.tr('project.activity'),
          children: [
            if (plan.activity.isEmpty)
              DesignLabel(context.tr('project.none_yet')),
            for (final a in plan.activity.take(6)) _ActivityRow(p, a),
          ],
        ),
      ],
    );
  }
}

/// Amber from four fifths of the budget, red above it.
Color? exposureColor(double? exposure) => switch (exposure) {
  final e? when e > 1 => DesignColor.red,
  final e? when e >= .8 => DesignColor.amber,
  _ => null,
};

class _Figures extends StatelessWidget {
  const _Figures(this.project, {required this.needs});
  final ProjectDetail project;
  final int needs;

  @override
  Widget build(BuildContext context) {
    final p = project;
    final delivery = deliveryProgress(p.plan);
    final next = p.plan.nextMilestone;
    final ref = next == null ? null : p.plan.milestoneReference(next);
    final at = next == null ? null : p.plan.milestoneForecast(next, p.schedule);
    final slip = next == null ? 0 : p.plan.milestoneSlip(next, p.schedule);
    final m = p.budget;
    return Column(
      spacing: 10,
      children: [
        FigureGrid([
          ProjectFigure(
            context.tr('project.accepted_delivery'),
            percentText(context, delivery.share),
            progress: delivery.share ?? 0,
            color: DesignColor.green,
            note: context.tr(
              'project.delivery_note',
              namedArgs: {
                'n': '${delivery.accepted}',
                'of': '${delivery.total}',
                'tasks': percentText(context, taskProgress(p.plan).share),
              },
            ),
          ),
          if (p.plan.simple)
            ProjectFigure(
              context.tr('project.needs_attention'),
              '$needs',
              note: context.tr('project.needs_attention_sub'),
            )
          // The server sends an empty budget to people who can't see money:
          // that isn't "no budget".
          else if (!p.can.seeMoney)
            ProjectFigure(
              context.tr('project.budget_exposure'),
              context.tr('project.money_hidden'),
              note: context.tr('project.money_hidden_hint'),
            )
          else
            ProjectFigure(
              context.tr('project.budget_exposure'),
              percentText(context, m.exposure),
              color: exposureColor(m.exposure),
              note: m.budget == null
                  ? context.tr('project.no_budget')
                  : context.tr(
                      'project.forecast_of',
                      namedArgs: {
                        'f': naira(context, m.forecast),
                        'b': naira(context, m.budget),
                      },
                    ),
            ),
        ]),
        SizedBox(
          width: double.infinity,
          child: ProjectFigure(
            context.tr('project.next_milestone'),
            next?.name ?? context.tr('project.none_open'),
            note: next == null
                ? null
                : [
                    projectDay(context, ref),
                    if (at == null)
                      context.tr('project.plan_needs_dates')
                    else if (slip > 0)
                      context.plural(
                        'project.forecast_late',
                        slip,
                        namedArgs: {'date': projectDay(context, at)},
                      )
                    else
                      context.tr('project.forecast_on_time'),
                  ].join(' · '),
          ),
        ),
      ],
    );
  }
}
