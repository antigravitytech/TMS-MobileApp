import '../../domain/project_capacity.dart';
import 'project_form.dart';
import 'project_ui.dart';

/// Someone with more than they can do in a week, and who has room.
class CapacityConflictRow extends ConsumerWidget {
  const CapacityConflictRow(this.project, this.conflict, {super.key});
  final ProjectDetail project;
  final CapacityConflict conflict;

  Future<void> _handOver(
    BuildContext context,
    WidgetRef ref,
    List<PlanTask> tasks,
    List<String> others,
  ) {
    final p = project;
    return showPlanForm(
      context,
      ref,
      p.id,
      title: context.tr(
        'project.hand_over_title',
        namedArgs: {'name': p.firstName(conflict.person)},
      ),
      fields: [
        FormFieldSpec.choice('task', context.tr('project.hand_over_task'), [
          for (final t in tasks) (t.id, t.title),
        ], tasks.first.id),
        FormFieldSpec.choice('to', context.tr('project.hand_over_to'), [
          for (final id in others) (id, p.nameOf(id)),
        ], conflict.room.firstOrNull?.$1 ?? others.first),
      ],
      button: context.tr('project.hand_over'),
      change: (e, v) => e.handOver(v.text('task'), v.text('to')),
      undo: true,
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final (p, c) = (project, conflict);
    final tasks = [
      for (final t in p.plan.tasks)
        if (t.owner == c.person && t.open) t,
    ];
    final others = [
      for (final id in p.team)
        if (id != c.person) id,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 6,
      children: [
        Text(
          context.tr(
            'project.conflict_line',
            namedArgs: {
              'name': p.firstName(c.person),
              'h': '${c.load.hours.round()}',
              'cap': '${c.load.capacity}',
              'date': projectShortDay(context, c.week),
            },
          ),
        ),
        DesignLabel(
          c.room.isEmpty
              ? context.tr('project.no_room')
              : context.tr(
                  'project.has_room',
                  namedArgs: {
                    'list': [
                      for (final (id, share) in c.room)
                        '${p.firstName(id)} (${percentText(context, share)})',
                    ].join(', '),
                  },
                ),
        ),
        if (p.can.manage &&
            !p.plan.closed &&
            tasks.isNotEmpty &&
            others.isNotEmpty)
          KitMiniButton(
            context.tr('project.hand_over'),
            onPressed: () => _handOver(context, ref, tasks, others),
          ),
      ],
    );
  }
}

/// Hours asked for from other teams.
class CapacityExchange extends ConsumerWidget {
  const CapacityExchange(this.project, {super.key});
  final ProjectDetail project;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = project;
    final edit = p.can.manage && !p.plan.closed;
    final specialist = context.tr('project.specialist');
    return ProjectCard(
      title: context.tr('project.capacity_exchange'),
      spacing: 14,
      children: [
        DesignLabel(context.tr('project.exchange_hint')),
        for (final b in p.plan.bookings)
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 6,
            children: [
              Text(
                '${b.skill} · '
                '${context.tr('project.ts.hours', namedArgs: {'n': '${b.hours}'})}',
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              StateChip(
                context.tr(
                  'project.booking_status.${b.pending ? 'pending' : 'approved'}',
                ),
                b.pending ? DesignColor.amber : DesignColor.green,
              ),
              if (edit && b.pending)
                KitMiniButton(
                  context.tr('project.approve_as_rm'),
                  onPressed: () => saveProject(
                    context,
                    ref,
                    p.id,
                    (e) => e.approveBooking(b.id),
                  ),
                ),
            ],
          ),
        if (edit)
          ProjectAdd(
            context.tr('project.request_booking'),
            () => showPlanForm(
              context,
              ref,
              p.id,
              title: context.tr('project.request_booking'),
              fields: [
                FormFieldSpec.text('skill', context.tr('project.f.skill')),
                FormFieldSpec.number(
                  'hours',
                  context.tr('project.f.hours'),
                  required: true,
                  initial: '16',
                  min: 1,
                ),
              ],
              button: context.tr('project.request_booking'),
              change: (e, v) => e.requestBooking(
                v.text('skill').isEmpty ? specialist : v.text('skill'),
                v.number('hours')!.round(),
              ),
            ),
          ),
      ],
    );
  }
}
