import 'project_deliverable_sheet.dart';
import 'project_ui.dart';

/// A deliverable: who owns and confirms it, how far it is, and what to do
/// with it next.
class DeliverableCard extends ConsumerWidget {
  const DeliverableCard(this.project, this.deliverable, {super.key});
  final ProjectDetail project;
  final Deliverable deliverable;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final (p, d) = (project, deliverable);
    final state = p.plan.shownState(d);
    final tasks = p.plan.tasksOf(d.id);
    final done = tasks.where((t) => t.state == PlanTaskState.done).length;
    final late = p.plan.deliverableSlip(d, p.schedule);
    void open() => showDeliverable(context, ref, p.id, d.id);
    final left = tasks.length - done;
    return DesignCard(
      onTap: open,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 8,
        children: [
          Text(
            d.version > 1 ? '${d.name} · v${d.version}' : d.name,
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
          ),
          DesignLabel(
            context.tr(
              'project.del_meta',
              namedArgs: {
                'owner': p.firstName(d.owner),
                'reviewer': p.confirmersOf(d).map(p.firstName).join(', '),
                'done': '$done',
                'total': '${tasks.length}',
                'date': projectShortDay(context, d.due),
              },
            ),
          ),
          if (late > 0)
            DesignLabel(
              context.plural('project.late_by', late),
              color: DesignColor.red,
            ),
          ProjectBar(
            tasks.isEmpty ? 0 : done / tasks.length,
            color: state == DeliverableState.accepted
                ? DesignColor.green
                : null,
          ),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              StateChip(
                deliverableStateName(context, state),
                deliverableColor(context, state),
              ),
              ...switch (state) {
                DeliverableState.submitted when p.mayReview(d) => [
                  KitMiniButton(
                    context.tr('project.review'),
                    primary: true,
                    onPressed: open,
                  ),
                ],
                DeliverableState.submitted => [
                  DesignLabel(
                    context.tr(
                      'project.with_reviewer',
                      namedArgs: {
                        'name': p.stillToConfirm(d).map(p.firstName).join(', '),
                      },
                    ),
                  ),
                ],
                DeliverableState.accepted ||
                DeliverableState.notRecorded ||
                DeliverableState.cancelled => const <Widget>[],
                _ when left > 0 => [
                  DesignLabel(context.plural('project.tasks_left', left)),
                ],
                _ when p.maySubmit(d) && !p.plan.closed => [
                  KitMiniButton(
                    context.tr(submitLabel(state)),
                    onPressed: open,
                  ),
                ],
                _ => const <Widget>[],
              },
            ],
          ),
        ],
      ),
    );
  }
}
