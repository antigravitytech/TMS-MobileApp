import 'project_plan.dart';

/// Adding work to a plan, as the web's Work tab does.
extension PlanTaskEdits on ProjectDetail {
  /// The deliverables [person] may add work to: any for a manager, their
  /// own otherwise.
  List<Deliverable> addableFor(String person) => [
    for (final d in deliverables)
      if (d.state != DeliverableState.cancelled &&
          (canManage || d.owner == person))
        d,
  ];

  /// Whether [person] can add work even though nothing fits yet: a
  /// manager of a plan with no open deliverable gets one made for them.
  bool needsDeliverableFor(String person) =>
      !closed && canManage && addableFor(person).isEmpty;

  /// The plan with a deliverable named after the project, for plans made
  /// without any, such as a quick gig.
  ProjectDetail withDeliverable(String id) => copyWith(
    deliverables: [
      ...deliverables,
      Deliverable(
        id: id,
        name: name,
        owner: me,
        reviewer: acceptOwner.isEmpty ? me : acceptOwner,
      ),
    ],
  );

  /// Adds a milestone on [date], as the web's "+ Milestone" does.
  ProjectDetail addMilestone(
    String id, {
    required String title,
    required DateTime date,
    required DateTime now,
  }) {
    final label = title.trim();
    return copyWith(
      milestones: [
        ...milestones,
        PlanMilestone(
          id: id,
          name: label,
          date: DateTime(date.year, date.month, date.day),
        ),
      ],
      activity: [
        ...activity,
        (at: now, who: me, text: 'Milestone added: $label'),
      ],
    );
  }

  /// Adds a one-day task starting today under [deliverable]. New work on an
  /// accepted deliverable reopens it as a changed version.
  ProjectDetail addPlanTask(
    String id, {
    required String title,
    required String deliverable,
    required String owner,
    required DateTime now,
  }) {
    final name = title.trim();
    return copyWith(
      tasks: [
        ...tasks,
        PlanTask(
          id: id,
          title: name,
          deliverable: deliverable,
          owner: owner,
          start: DateTime(now.year, now.month, now.day),
        ),
      ],
      deliverables: [
        for (final d in deliverables)
          d.id == deliverable && d.state == DeliverableState.accepted
              ? d.copyWith(
                  state: DeliverableState.changed,
                  version: d.version + 1,
                )
              : d,
      ],
      activity: [...activity, (at: now, who: me, text: 'Task added: $name')],
    );
  }
}
