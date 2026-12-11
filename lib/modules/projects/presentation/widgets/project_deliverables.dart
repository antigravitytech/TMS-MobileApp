part of '../project_detail_screen.dart';

Color deliverableColor(DeliverableState s) => switch (s) {
  DeliverableState.accepted => DesignColor.green,
  DeliverableState.submitted => DesignColor.blue,
  DeliverableState.returned || DeliverableState.changed => DesignColor.red,
  DeliverableState.inProgress => DesignColor.purple,
  DeliverableState.notRecorded => DesignColor.amber,
  _ => DesignColor.teal,
};

class _Deliverables extends ConsumerWidget {
  const _Deliverables({required this.project});
  final ProjectDetail project;

  Future<void> _submit(
    BuildContext context,
    WidgetRef ref,
    Deliverable d,
  ) async {
    final toast = context.tr(
      'project.sheet.submitted',
      namedArgs: {'name': project.nameOf(d.reviewer)},
    );
    try {
      await ref.read(projectDetailProvider(project.id).notifier).submit(d);
      if (context.mounted) designToast(context, toast);
    } catch (error) {
      if (context.mounted) projectError(context, error);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = project;
    final add = p.canManage && !p.closed;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 10,
      children: [
        DesignTitle(
          context.tr('project.deliverables'),
          action: add ? context.tr('project.add') : null,
          onTap: add ? () => showAddDeliverableSheet(context, p) : null,
        ),
        if (p.deliverables.isEmpty)
          DesignCard(
            onTap: add ? () => showAddDeliverableSheet(context, p) : null,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 4,
              children: [
                Text(
                  context.tr('project.first_deliverable'),
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                DesignLabel(context.tr('project.first_deliverable_body')),
              ],
            ),
          ),
        for (final d in p.deliverables)
          Builder(
            builder: (context) {
              final tasks = p.tasksOf(d).toList();
              final done = tasks
                  .where((t) => t.state == PlanTaskState.done)
                  .length;
              final color = deliverableColor(d.state);
              final review =
                  d.state == DeliverableState.submitted && d.reviewer == p.me;
              final submit =
                  !p.closed && d.state.submittable && d.owner == p.me;
              return DesignCard(
                onTap: () => showDeliverableSheet(context, p.id, d.id),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 8,
                  children: [
                    Row(
                      spacing: 8,
                      children: [
                        Expanded(
                          child: Text(
                            d.name,
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        Text(
                          'v${d.version}',
                          style: TextStyle(fontSize: 12, color: context.muted),
                        ),
                      ],
                    ),
                    DesignLabel(
                      [
                        context.tr(
                          'project.del_meta',
                          namedArgs: {
                            'owner': p.nameOf(d.owner).split(' ').first,
                            'reviewer': p.nameOf(d.reviewer).split(' ').first,
                            'done': '$done',
                            'total': '${tasks.length}',
                          },
                        ),
                        if (d.due case final due?)
                          context.tr(
                            'project.due',
                            namedArgs: {'date': projectDay(context, due)},
                          ),
                      ].join(' · '),
                    ),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                        value: tasks.isEmpty ? 0 : done / tasks.length,
                        minHeight: 5,
                        color: d.state == DeliverableState.accepted
                            ? DesignColor.green
                            : DesignColor.purple,
                        backgroundColor: context.raised,
                      ),
                    ),
                    Row(
                      children: [
                        // The chip takes all the room the button leaves.
                        Expanded(
                          child: Align(
                            alignment: AlignmentDirectional.centerStart,
                            child: TmsChip(
                              label: context.tr('project.del.${d.state.code}'),
                              color: color,
                              dot: true,
                              compact: true,
                            ),
                          ),
                        ),
                        if (review)
                          KitMiniButton(
                            context.tr('project.review'),
                            primary: true,
                            onPressed: () =>
                                showDeliverableSheet(context, p.id, d.id),
                          )
                        else if (submit)
                          KitMiniButton(
                            context.tr(
                              d.state == DeliverableState.returned
                                  ? 'project.resubmit'
                                  : 'project.submit_for_review',
                            ),
                            onPressed: () => _submit(context, ref, d),
                          )
                        else if (d.state == DeliverableState.submitted)
                          DesignLabel(
                            context.tr(
                              'project.with_reviewer',
                              namedArgs: {'name': p.nameOf(d.reviewer)},
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              );
            },
          ),
      ],
    );
  }
}

class _Priority extends StatelessWidget {
  const _Priority({required this.project});
  final ProjectDetail project;
  @override
  Widget build(BuildContext context) {
    final actions = priorityActions(project, DateTime.now());
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 10,
      children: [
        DesignTitle(context.tr('project.priority')),
        if (actions.isEmpty)
          DesignCard(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
            child: DesignLabel(context.tr('project.pa_none'), centered: true),
          )
        else
          DesignSection(
            children: [
              for (final a in actions.take(6))
                DesignTile(
                  icon: switch (a.kind) {
                    PriorityKind.review => TmsIcons.verified,
                    PriorityKind.blocked => TmsIcons.warning,
                    PriorityKind.overdue => TmsIcons.clock,
                  },
                  color: switch (a.kind) {
                    PriorityKind.review => DesignColor.blue,
                    PriorityKind.blocked => DesignColor.red,
                    PriorityKind.overdue => DesignColor.amber,
                  },
                  title: context.tr(
                    'project.pa_${a.kind.name}',
                    namedArgs: {'name': a.name},
                  ),
                  subtitle: switch (a.kind) {
                    PriorityKind.review => context.tr(
                      'project.pa_you_review',
                      namedArgs: {'who': a.who},
                    ),
                    PriorityKind.overdue => context.tr(
                      'project.pa_was_due',
                      namedArgs: {
                        'date': projectDay(context, a.date!),
                        'who': a.who,
                      },
                    ),
                    PriorityKind.blocked => a.who,
                  },
                  onTap: a.deliverable == null
                      ? null
                      : () => showDeliverableSheet(
                          context,
                          project.id,
                          a.deliverable!.id,
                        ),
                ),
            ],
          ),
      ],
    );
  }
}
