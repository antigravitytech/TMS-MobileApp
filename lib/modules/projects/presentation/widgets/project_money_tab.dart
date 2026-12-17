import 'dart:math' as math;

import '../../domain/project_money.dart';
import 'project_add_forms.dart';
import 'project_form.dart';
import 'project_overview_tab.dart' show exposureColor;
import 'project_ui.dart';

/// The budget, what was spent and promised, and at the Advanced level the
/// margin and earned value.
class ProjectMoneyTab extends ConsumerWidget {
  const ProjectMoneyTab(this.project, {super.key});
  final ProjectDetail project;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = project;
    final m = p.budget;
    final budget = p.plan.budget;
    final edit = p.can.editMoney && !p.plan.closed;
    if (m.budget == null && budget.entries.isEmpty) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DesignEmpty(
            context.tr('project.no_budget_yet'),
            context.tr('project.no_budget_hint'),
            icon: TmsIcons.card,
          ),
          if (edit)
            DesignButton(
              context.tr('project.set_budget'),
              onPressed: () => _setBudget(context, ref, p),
            ),
        ],
      );
    }
    final exposure = exposureColor(m.exposure);
    ProjectFigure figure(
      String label,
      double? amount, [
      String? note,
      Color? color,
    ]) => ProjectFigure(
      context.tr('project.$label'),
      naira(context, amount),
      note: note == null ? null : context.tr('project.$note'),
      color: color,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: DesignSpace.item,
      children: [
        FigureGrid([
          figure('budget', m.budget),
          figure('actual_cost', m.actual, 'actual_sub'),
          figure('outstanding', m.outstanding, 'outstanding_sub'),
          figure('remaining_estimate', m.remaining, 'remaining_sub'),
          figure('forecast_final', m.forecast, 'forecast_sub', exposure),
          figure('available_to_commit', m.available, 'available_sub'),
        ]),
        if (edit)
          ProjectAdd(
            context.tr(
              m.budget == null ? 'project.set_budget' : 'project.change_budget',
            ),
            () => _setBudget(context, ref, p),
            icon: m.budget == null ? TmsIcons.add : TmsIcons.edit,
          ),
        ProjectCard(
          title: context.tr('project.exposure'),
          action: Text(
            percentText(context, m.exposure),
            style: TextStyle(fontWeight: FontWeight.w700, color: exposure),
          ),
          children: [
            ProjectBar(m.exposure ?? 0, color: exposure),
            DesignLabel(context.tr('project.exposure_note')),
          ],
        ),
        if (p.plan.advanced && m.revenue != null)
          FigureGrid([
            ProjectFigure(
              context.tr(
                'project.revenue',
                namedArgs: {'basis': budget.revenueBasis ?? ''},
              ),
              naira(context, m.revenue),
            ),
            figure(
              'margin',
              m.margin,
              null,
              (m.margin ?? 0) < 0 ? DesignColor.red : null,
            ),
            ProjectFigure(
              context.tr('project.margin_pct'),
              '${(m.marginShare! * 100).toStringAsFixed(1)}%',
            ),
          ]),
        if (p.plan.advanced) EarnedValueCard(p.plan),
        ProjectCard(
          title: context.tr('project.entries'),
          spacing: 14,
          children: [
            if (budget.entries.isEmpty)
              DesignLabel(context.tr('project.none_yet')),
            for (final e in budget.entries)
              _Entry(
                e,
                m.commitments.where((c) => c.entry.id == e.id).firstOrNull,
              ),
            if (edit)
              ProjectAdd(
                context.tr('project.expense_invoice'),
                () => showAddEntry(context, ref, p, EntryKind.actual),
              ),
            if (edit && !p.plan.simple)
              ProjectAdd(
                context.tr('project.commitment'),
                () => showAddEntry(context, ref, p, EntryKind.commitment),
              ),
          ],
        ),
      ],
    );
  }
}

/// Sets the budget, or changes it. Once a cost baseline is approved, the
/// change goes to the approver instead.
Future<void> _setBudget(
  BuildContext context,
  WidgetRef ref,
  ProjectDetail p,
) async {
  final cap = p.plan.budget.cap;
  final change = cap > 0;
  final approval = change && p.plan.advanced && p.plan.costBaseline != null;
  final title = context.tr(
    change ? 'project.change_budget' : 'project.set_budget',
  );
  final done = context.tr('project.saved');
  final saved = await showProjectForm(
    context,
    title: title,
    hint: !change
        ? null
        : context.tr(
            approval
                ? 'project.change_budget_baselined'
                : 'project.change_budget_hint',
            namedArgs: {'amount': naira(context, cap)},
          ),
    fields: [
      FormFieldSpec.number(
        'cap',
        context.tr(change ? 'project.f.new_budget' : 'project.f.amount'),
        required: true,
        min: 0,
        initial: change ? '${cap.round()}' : '',
      ),
    ],
    button: context.tr(approval ? 'project.send_for_approval' : 'project.save'),
    save: (v) async {
      final to = v.number('cap')!;
      if (to == cap) return null;
      await ref
          .read(projectDetailProvider(p.id).notifier)
          .edit((e) => e.setBudget(to));
      return null;
    },
  );
  if (saved && context.mounted) projectSaved(context, done);
}

class _Entry extends StatelessWidget {
  const _Entry(this.entry, this.commitment);
  final BudgetEntry entry;
  final Commitment? commitment;

  @override
  Widget build(BuildContext context) {
    final e = entry;
    final actual = e.kind == EntryKind.actual;
    return Row(
      spacing: 10,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 5,
            children: [
              Text(
                e.label.isEmpty ? e.supplier : e.label,
                style: const TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
              StateChip(
                context.tr('project.entry_kind.${e.kind.name}'),
                actual ? DesignColor.blue : DesignColor.amber,
              ),
              if (e.externalId case final invoice?) DesignLabel(invoice),
              if (commitment case final c?)
                DesignLabel(
                  context.tr(
                    'project.commit_progress',
                    namedArgs: {
                      'a': naira(context, c.consumed),
                      'b': naira(context, math.max(0, e.amount - c.consumed)),
                    },
                  ),
                ),
            ],
          ),
        ),
        Text(
          naira(context, e.amount),
          style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700),
        ),
      ],
    );
  }
}

/// Earned value against the approved cost baseline.
class EarnedValueCard extends StatelessWidget {
  const EarnedValueCard(this.plan, {super.key});
  final ProjectPlan plan;

  @override
  Widget build(BuildContext context) {
    final e = earnedValue(plan);
    if (e == null) {
      return ProjectCard(
        title: context.tr('project.ev.title'),
        children: [DesignLabel(context.tr('project.ev_unavailable'))],
      );
    }
    String ratio(double? n, int digits) =>
        n?.toStringAsFixed(digits) ?? context.tr('project.health.na');
    return ProjectCard(
      title: context.tr('project.ev.title'),
      spacing: DesignSpace.item,
      children: [
        DesignLabel(
          context.tr(
            'project.ev.approved',
            namedArgs: {
              'date': projectDay(context, plan.costBaseline!.approved),
            },
          ),
        ),
        for (final (label, value, note) in [
          ('pv', naira(context, e.pv), context.tr('project.ev.pv_sub')),
          ('ev', naira(context, e.ev), context.tr('project.ev.ev_sub')),
          ('ac', naira(context, e.ac), context.tr('project.ev.ac_sub')),
          ('spi', ratio(e.spi, 2), 'EV ÷ PV'),
          ('cpi', ratio(e.cpi, 3), 'EV ÷ AC'),
          ('cv', naira(context, e.cv), 'EV − AC'),
          ('sv', naira(context, e.sv), 'EV − PV'),
          (
            'eac',
            e.eac == null
                ? context.tr('project.health.na')
                : naira(context, e.eac),
            context.tr('project.ev.eac_sub'),
          ),
        ])
          Row(
            spacing: 10,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(context.tr('project.ev.$label')),
                    DesignLabel(note),
                  ],
                ),
              ),
              Text(value, style: const TextStyle(fontWeight: FontWeight.w700)),
            ],
          ),
        DesignLabel(context.tr('project.ev.note')),
      ],
    );
  }
}
