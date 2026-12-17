import '../../domain/project_money.dart';
import 'project_form.dart';
import 'project_task_actions.dart';
import 'project_ui.dart';

/// Something someone will accept, with a first task under it.
Future<bool> showAddDeliverable(
  BuildContext context,
  WidgetRef ref,
  ProjectDetail p,
) => showPlanForm(
  context,
  ref,
  p.id,
  title: context.tr('project.add_deliverable'),
  hint: context.tr('project.add_deliverable_hint'),
  fields: [
    FormFieldSpec.text(
      'name',
      context.tr('project.f.name'),
      hint: context.tr('project.f.del_placeholder'),
      required: true,
    ),
    FormFieldSpec.choice(
      'owner',
      context.tr('project.owner'),
      personChoices(p, p.me),
      p.me,
    ),
    FormFieldSpec.text('accept', context.tr('project.f.accepted_when')),
  ],
  button: context.tr('project.add'),
  change: (e, v) => e.addDeliverable(
    name: v.text('name'),
    owner: v.text('owner'),
    accept: v.text('accept'),
    taskTitle: context.tr(
      'project.prepare',
      namedArgs: {'name': v.text('name')},
    ),
  ),
);

/// A dated promise, reached once the deliverables picked are accepted.
Future<bool> showAddMilestone(
  BuildContext context,
  WidgetRef ref,
  ProjectDetail p,
) => showPlanForm(
  context,
  ref,
  p.id,
  title: context.tr('project.add_milestone'),
  fields: [
    FormFieldSpec.text(
      'name',
      context.tr('project.f.milestone_name'),
      hint: context.tr('project.f.milestone_placeholder'),
      required: true,
    ),
    FormFieldSpec.date(
      'date',
      context.tr('project.f.date'),
      addWorkingDays(today(), 10),
    ),
    FormFieldSpec.checks(
      'deliverables',
      context.tr('project.f.achieved_when'),
      [
        for (final d in p.plan.deliverables)
          if (!d.cancelled) (d.id, d.name),
      ],
    ),
  ],
  button: context.tr('project.add'),
  change: (e, v) => e.addMilestone(
    name: v.text('name'),
    date: v.date('date'),
    deliverables: v.checks('deliverables'),
  ),
);

/// Money spent, or promised to a supplier. An invoice number already in the
/// plan adds nothing.
Future<bool> showAddEntry(
  BuildContext context,
  WidgetRef ref,
  ProjectDetail p,
  EntryKind kind,
) async {
  final actual = kind == EntryKind.actual;
  final open = [
    for (final c in money(p.plan).commitments)
      if (c.entry.amount > c.consumed) c,
  ];
  final done = context.tr('project.saved');
  final duplicate = context.tr('project.duplicate_invoice');
  final saved = await showProjectForm(
    context,
    title: context.tr(
      actual ? 'project.record_expense' : 'project.record_commitment',
    ),
    fields: [
      FormFieldSpec.text(
        'label',
        context.tr('project.f.what_for'),
        required: true,
      ),
      FormFieldSpec.number(
        'amount',
        context.tr('project.f.amount'),
        required: true,
        min: 1,
      ),
      if (actual && open.isNotEmpty)
        FormFieldSpec.choice('against', context.tr('project.f.against'), [
          ('', context.tr('project.f.not_against')),
          for (final c in open)
            (
              c.entry.id,
              '${c.entry.label} '
                  '(${naira(context, c.entry.amount - c.consumed)})',
            ),
        ], ''),
      if (actual)
        FormFieldSpec.text('invoice', context.tr('project.f.invoice_no')),
    ],
    button: context.tr('project.add'),
    save: (v) async {
      final added = await ref
          .read(projectDetailProvider(p.id).notifier)
          .tryEdit(
            (e) => e.addEntry(
              kind: kind,
              amount: v.number('amount')!,
              label: v.text('label'),
              consumes: v.text('against').isEmpty ? null : v.text('against'),
              invoice: v.text('invoice').isEmpty ? null : v.text('invoice'),
            ),
          );
      return added ? null : duplicate;
    },
  );
  if (saved && context.mounted) projectSaved(context, done);
  return saved;
}
