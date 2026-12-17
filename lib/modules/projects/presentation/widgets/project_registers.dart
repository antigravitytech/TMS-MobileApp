import 'project_form.dart';
import 'project_task_actions.dart';
import 'project_ui.dart';

/// Risks and issues, and the changes asked for.
class ProjectRegisters extends ConsumerWidget {
  const ProjectRegisters(this.project, {super.key});
  final ProjectDetail project;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = project;
    final open = !p.plan.closed;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: DesignSpace.item,
      children: [
        ProjectCard(
          title: context.tr('project.risks_issues'),
          spacing: 14,
          children: [
            if (p.plan.risks.isEmpty)
              DesignLabel(context.tr('project.nothing_recorded')),
            for (final r in p.plan.risks) _RiskRow(p, r),
            if (p.can.manage && open)
              ProjectAdd(
                context.tr('project.add_to_register'),
                () => _addRisk(context, ref, p),
              ),
          ],
        ),
        ProjectCard(
          title: context.tr('project.scope_changes'),
          spacing: 14,
          children: [
            if (p.plan.changes.isEmpty)
              DesignLabel(context.tr('project.no_changes')),
            for (final c in p.plan.changes) _ChangeRow(p, c),
            if (p.can.decide && open)
              ProjectAdd(
                context.tr('project.request_change'),
                () => _requestChange(context, ref, p),
              ),
          ],
        ),
      ],
    );
  }
}

Future<void> _addRisk(BuildContext context, WidgetRef ref, ProjectDetail p) =>
    showPlanForm(
      context,
      ref,
      p.id,
      title: context.tr('project.add_to_register'),
      fields: [
        FormFieldSpec.choice('type', context.tr('project.f.type'), [
          for (final type in const ['Risk', 'Issue'])
            (type, context.tr('project.risk_type.$type')),
        ], 'Risk'),
        FormFieldSpec.text(
          'title',
          context.tr('project.f.risk_title'),
          required: true,
        ),
        FormFieldSpec.text('next', context.tr('project.f.next_action')),
        FormFieldSpec.choice(
          'owner',
          context.tr('project.owner'),
          personChoices(p, p.me),
          p.me,
        ),
      ],
      button: context.tr('project.add'),
      change: (e, v) => e.addRisk(
        issue: v.text('type') == 'Issue',
        title: v.text('title'),
        next: v.text('next'),
        owner: v.text('owner'),
      ),
    );

Future<void> _requestChange(
  BuildContext context,
  WidgetRef ref,
  ProjectDetail p,
) => showPlanForm(
  context,
  ref,
  p.id,
  title: context.tr('project.request_change'),
  hint: context.tr('project.request_change_hint'),
  fields: [
    FormFieldSpec.text(
      'title',
      context.tr('project.f.what_changes'),
      required: true,
    ),
    FormFieldSpec.number(
      'days',
      context.tr('project.f.extra_days'),
      initial: '3',
      min: 0,
    ),
    // A change can also lower the budget.
    FormFieldSpec.number(
      'cost',
      context.tr('project.f.extra_cost'),
      initial: '0',
    ),
    FormFieldSpec.text('deliverable', context.tr('project.f.new_deliverable')),
  ],
  button: context.tr('project.send_for_approval'),
  change: (e, v) => e.requestChange(
    title: v.text('title'),
    days: v.number('days')?.round() ?? 0,
    cost: v.number('cost') ?? 0,
    deliverable: v.text('deliverable'),
  ),
);

class _RiskRow extends ConsumerWidget {
  const _RiskRow(this.project, this.risk);
  final ProjectDetail project;
  final ProjectRisk risk;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final (p, r) = (project, risk);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 6,
      children: [
        Text(
          r.title,
          style: TextStyle(
            fontSize: 14.5,
            fontWeight: FontWeight.w600,
            color: r.open ? null : context.muted,
            decoration: r.open ? null : TextDecoration.lineThrough,
          ),
        ),
        DesignLabel(
          context.plural(
            'project.risk_meta',
            workDiff(r.opened, today()),
            namedArgs: {'who': p.firstName(r.owner), 'next': r.next},
          ),
        ),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            StateChip(
              context.tr('project.risk_type.${r.issue ? 'Issue' : 'Risk'}'),
              r.issue ? DesignColor.red : DesignColor.amber,
            ),
            if (!r.open)
              DesignLabel(context.tr('project.closed'))
            else if (p.can.manage && !p.plan.closed)
              KitMiniButton(
                context.tr('project.close_it'),
                onPressed: () => saveProject(
                  context,
                  ref,
                  p.id,
                  (e) => e.closeRisk(r.id),
                  done: context.tr('project.closed'),
                  undo: true,
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _ChangeRow extends ConsumerWidget {
  const _ChangeRow(this.project, this.change);
  final ProjectDetail project;
  final ScopeChange change;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final (p, c) = (project, change);
    void decide({required bool approve}) => saveProject(
      context,
      ref,
      p.id,
      (e) => e.decideChange(c.id, approve: approve),
      done: context.tr(
        approve ? 'project.change_approved' : 'project.change_rejected',
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 6,
      children: [
        Text(
          c.title,
          style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600),
        ),
        StateChip(
          context.tr('project.change_status.${c.status.name}'),
          switch (c.status) {
            ChangeStatus.pending => DesignColor.amber,
            ChangeStatus.approved => DesignColor.green,
            ChangeStatus.rejected => context.muted,
          },
        ),
        DesignLabel(
          [
            context.plural(
              'project.impact',
              c.days,
              namedArgs: {
                'cost': c.cost == 0
                    ? context.tr('project.no_cost')
                    : '${c.cost > 0 ? '+' : ''}${naira(context, c.cost)}',
              },
            ),
            if (c.deliverables.isNotEmpty)
              context.tr(
                'project.new_items',
                namedArgs: {'list': c.deliverables.join(', ')},
              ),
            if (c.milestones.isNotEmpty)
              context.tr(
                'project.moves',
                namedArgs: {'list': c.milestones.join(', ')},
              ),
          ].join(' · '),
        ),
        if (c.status != ChangeStatus.pending)
          DesignLabel(
            [
              context.tr(
                c.status == ChangeStatus.approved
                    ? 'project.applied_revision'
                    : 'project.plan_unchanged',
              ),
              '${p.firstName(c.decidedBy)} ${projectDay(context, c.decidedAt)}',
            ].join(' · '),
          )
        else if (p.can.decide && !p.plan.closed)
          Row(
            spacing: 8,
            children: [
              KitMiniButton(
                context.tr('project.approve'),
                primary: true,
                onPressed: () => decide(approve: true),
              ),
              KitMiniButton(
                context.tr('project.reject'),
                onPressed: () => decide(approve: false),
              ),
            ],
          ),
      ],
    );
  }
}
