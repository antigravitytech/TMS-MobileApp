import 'project.dart';
import 'project_plan.dart';

enum HealthLevel { green, amber, red, na }

HealthLevel worst(Iterable<HealthLevel> levels) {
  var out = HealthLevel.green;
  for (final l in levels) {
    if (l == HealthLevel.red) return l;
    if (l == HealthLevel.amber) out = l;
  }
  return out;
}

/// When a milestone's work is now expected to finish: the last end date of
/// its deliverables' tasks.
DateTime? milestoneForecast(ProjectDetail p, PlanMilestone m) {
  DateTime? latest;
  for (final t in p.tasks) {
    if (!m.deliverables.contains(t.deliverable)) continue;
    if (t.state == PlanTaskState.cancelled) continue;
    if (latest == null || t.end.isAfter(latest)) latest = t.end;
  }
  return latest;
}

/// Working days a milestone is forecast past its date.
int milestoneLate(ProjectDetail p, PlanMilestone m) {
  final date = m.date, forecast = milestoneForecast(p, m);
  if (date == null || forecast == null) return 0;
  return workingDaysBetween(date, forecast);
}

/// The earliest milestone whose deliverables aren't all accepted.
PlanMilestone? nextMilestone(ProjectDetail p) {
  bool done(PlanMilestone m) => m.deliverables.every(
    (id) => p.deliverables
        .where((d) => d.id == id)
        .every((d) => d.state == DeliverableState.accepted),
  );
  final open = p.milestones.where((m) => m.date != null && !done(m)).toList()
    ..sort((a, b) => a.date!.compareTo(b.date!));
  return open.firstOrNull;
}

Iterable<Deliverable> _counted(ProjectDetail p) =>
    p.deliverables.where((d) => d.state != DeliverableState.cancelled);

int acceptedCount(ProjectDetail p) =>
    _counted(p).where((d) => d.state == DeliverableState.accepted).length;

int deliverableCount(ProjectDetail p) => _counted(p).length;

/// Percent of tasks done, which isn't the same as accepted delivery.
int tasksDonePercent(ProjectDetail p) {
  final counted = p.tasks.where((t) => t.state != PlanTaskState.cancelled);
  if (counted.isEmpty) return 0;
  final done = counted.where((t) => t.state == PlanTaskState.done).length;
  return (done * 100 / counted.length).round();
}

/// Schedule is amber 1–5 working days late and red after that. Quality is
/// amber with returned work and red with a blocker. The worst one wins.
typedef HealthCheck = ({
  HealthLevel overall,
  HealthLevel schedule,
  PlanMilestone? lateMilestone,
  int lateDays,
  HealthLevel quality,
  int blocked,
  int returned,
});

HealthCheck healthCheck(ProjectDetail p) {
  PlanMilestone? late;
  var lateDays = 0;
  for (final m in p.milestones) {
    final n = milestoneLate(p, m);
    if (n > lateDays) {
      lateDays = n;
      late = m;
    }
  }
  final schedule = lateDays == 0
      ? HealthLevel.green
      : lateDays <= 5
      ? HealthLevel.amber
      : HealthLevel.red;
  final blocked = p.tasks.where((t) => t.state == PlanTaskState.blocked).length;
  final returned = p.deliverables
      .where((d) => d.state == DeliverableState.returned)
      .length;
  final quality = blocked > 0
      ? HealthLevel.red
      : returned > 0
      ? HealthLevel.amber
      : HealthLevel.green;
  return (
    overall: worst([schedule, quality]),
    schedule: schedule,
    lateMilestone: late,
    lateDays: lateDays,
    quality: quality,
    blocked: blocked,
    returned: returned,
  );
}

/// The health the cards and the page header show, as the web works it
/// out: a closed project is closed, otherwise the plan's own check.
ProjectHealth planHealth(ProjectDetail p) {
  if (p.closed) return ProjectHealth.closed;
  return switch (healthCheck(p).overall) {
    HealthLevel.red => ProjectHealth.offTrack,
    HealthLevel.amber => ProjectHealth.atRisk,
    HealthLevel.green || HealthLevel.na => ProjectHealth.onTrack,
  };
}

/// Percent of deliverables accepted, the figure the page calls Accepted
/// delivery.
int acceptedPercent(ProjectDetail p) {
  final total = deliverableCount(p);
  return total == 0 ? 0 : (acceptedCount(p) * 100 / total).round();
}

/// [item] with the figures its plan gives, so the card matches the page.
ProjectItem withPlan(ProjectItem item, ProjectDetail p, {bool draft = false}) {
  final next = nextMilestone(p);
  return ProjectItem(
    id: item.id,
    name: item.name,
    health: planHealth(p),
    owner: item.owner,
    mode: p.mode,
    progress: tasksDonePercent(p),
    accepted: acceptedPercent(p),
    draft: draft,
    milestone: next == null
        ? null
        : ProjectMilestone(
            next.name,
            next.date!,
            forecast: milestoneForecast(p, next),
          ),
  );
}

enum PriorityKind { review, blocked, overdue }

typedef PriorityAction = ({
  PriorityKind kind,
  String name,
  String who,
  DateTime? date,
  Deliverable? deliverable,
  PlanTask? task,
});

/// What needs someone now: reviews waiting on me, blocked and overdue work.
List<PriorityAction> priorityActions(ProjectDetail p, DateTime today) {
  final day = DateTime(today.year, today.month, today.day);
  return [
    for (final d in p.deliverables)
      if (d.state == DeliverableState.submitted && d.reviewer == p.me)
        (
          kind: PriorityKind.review,
          name: d.name,
          who: p.nameOf(d.owner),
          date: null,
          deliverable: d,
          task: null,
        ),
    for (final t in p.tasks)
      if (t.state == PlanTaskState.blocked)
        (
          kind: PriorityKind.blocked,
          name: t.title,
          who: p.nameOf(t.owner),
          date: null,
          deliverable: null,
          task: t,
        ),
    for (final t in p.tasks)
      if (t.open && t.state != PlanTaskState.blocked && t.end.isBefore(day))
        (
          kind: PriorityKind.overdue,
          name: t.title,
          who: p.nameOf(t.owner),
          date: t.end,
          deliverable: null,
          task: t,
        ),
  ];
}

/// Blocked, overdue or waiting for review.
int needsAttention(ProjectDetail p, DateTime today) =>
    p.tasks.where((t) => t.state == PlanTaskState.blocked).length +
    p.tasks
        .where(
          (t) =>
              t.open &&
              t.state != PlanTaskState.blocked &&
              t.end.isBefore(DateTime(today.year, today.month, today.day)),
        )
        .length +
    p.deliverables.where((d) => d.state == DeliverableState.submitted).length;

/// Plan changes. Each returns the new plan with a history and activity line,
/// stored as the plan's own English records, as the web app does.
extension ProjectWorkflow on ProjectDetail {
  ProjectDetail _with(Deliverable d, String line, DateTime now) => copyWith(
    deliverables: [
      for (final x in deliverables)
        x.id == d.id
            ? d.copyWith(history: [...d.history, (at: now, text: line)])
            : x,
    ],
    activity: [...activity, (at: now, who: me, text: line)],
  );

  ProjectDetail submit(
    Deliverable d,
    DateTime now, {
    List<String> files = const [],
  }) {
    final evidence = [...d.evidence, for (final f in files) (at: now, text: f)];
    final again =
        d.state == DeliverableState.returned ||
        d.state == DeliverableState.changed;
    return _with(
      d.copyWith(
        state: DeliverableState.submitted,
        version: again ? d.version + 1 : d.version,
        evidence: evidence,
        submittedBy: me,
        submittedAt: now,
      ),
      'Submitted “${d.name}” v${again ? d.version + 1 : d.version} for review',
      now,
    );
  }

  ProjectDetail accept(Deliverable d, DateTime now) => _with(
    d.copyWith(
      state: DeliverableState.accepted,
      acceptedVersion: d.version,
      acceptedBy: me,
    ),
    'Accepted “${d.name}” v${d.version}',
    now,
  );

  ProjectDetail returnFor(Deliverable d, String reason, DateTime now) => _with(
    d.copyWith(state: DeliverableState.returned, returnReason: reason),
    'Returned “${d.name}” v${d.version}: $reason',
    now,
  );

  ProjectDetail addEvidence(Deliverable d, String file, DateTime now) => _with(
    d.copyWith(evidence: [...d.evidence, (at: now, text: file)]),
    'Evidence added to “${d.name}”: $file',
    now,
  );

  ProjectDetail addDeliverable(
    String id, {
    required String name,
    required String owner,
    required String accept,
    required DateTime now,
  }) {
    final d = Deliverable(
      id: id,
      name: name,
      owner: owner,
      reviewer: acceptOwner.isEmpty ? me : acceptOwner,
      accept: accept,
    );
    final start = DateTime(now.year, now.month, now.day);
    return copyWith(
      deliverables: [...deliverables, d],
      tasks: [
        ...tasks,
        PlanTask(
          id: '$id-t1',
          title: 'Prepare $name',
          deliverable: id,
          owner: owner,
          start: start,
          duration: 2,
        ),
      ],
      milestones: milestones.isEmpty
          ? [
              PlanMilestone(
                id: '$id-m',
                name: name,
                date: addWorkingDays(start, 2),
                deliverables: [id],
              ),
            ]
          : milestones,
      activity: [
        ...activity,
        (at: now, who: me, text: 'Deliverable added: $name'),
      ],
    );
  }

  ProjectDetail close(String lesson, DateTime now) => copyWith(
    closed: true,
    closedAt: () => now,
    lesson: lesson,
    activity: [
      ...activity,
      (at: now, who: me, text: 'Project closed. Lesson: $lesson'),
    ],
  );

  ProjectDetail reopen(String reason, DateTime now) => copyWith(
    closed: false,
    closedAt: () => null,
    activity: [
      ...activity,
      (at: now, who: me, text: 'Project reopened: $reason'),
    ],
  );
}
