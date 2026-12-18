import 'plan_editor.dart';
import 'plan_schedule.dart';
import 'project.dart';
import 'project_health.dart';
import 'project_members.dart';
import 'project_money.dart';
import 'project_plan.dart';
import 'project_roles.dart';
import 'work_calendar.dart';

/// The project around a plan: its details and the people on it.
class ProjectInfo {
  const ProjectInfo({
    required this.id,
    required this.name,
    this.description = '',
    this.color = '#6658c0',
    this.confidential = false,
    this.start,
    this.target,
    this.ownerId = '',
    this.alternateId,
    this.workspaceId,
    this.members = const [],
    this.myRole,
    this.permissions,
    this.people = const {},
    this.photos = const {},
    this.invites = const [],
  });

  final String id, name, description, color, ownerId;

  /// Only its team can see it.
  final bool confidential;
  final DateTime? start, target;
  final String? alternateId, workspaceId;
  final List<ProjectMember> members;

  /// My role, and what the server says I may do.
  final String? myRole;
  final ProjectPermissions? permissions;

  /// Email invitations nobody has answered yet.
  final List<ProjectInvite> invites;

  /// Every person's name, by id.
  final Map<String, String> people;

  /// Profile photos, by user id, for the people who have one.
  final Map<String, String> photos;

  /// The owner and the alternate are always project managers.
  String? roleOf(String userId) => userId == ownerId || userId == alternateId
      ? 'project_manager'
      : members.where((m) => m.userId == userId).firstOrNull?.projectRole;

  /// Every project manager's id, the owner first.
  List<String> get managers => {
    if (ownerId.isNotEmpty) ownerId,
    for (final m in members)
      if (roleOf(m.userId) == 'project_manager') m.userId,
  }.toList();

  /// People with [role], such as `finance`.
  List<String> withRole(String role) => [
    for (final m in members)
      if (m.projectRole == role) m.userId,
  ];

  ProjectInfo withPeople(Map<String, String> names) =>
      copyWith(people: {...names, ...people});

  ProjectInfo copyWith({
    String? name,
    String? description,
    String? color,
    bool? confidential,
    DateTime? start,
    DateTime? target,
    String? ownerId,
    String? Function()? alternateId,
    List<ProjectMember>? members,
    List<ProjectInvite>? invites,
    Map<String, String>? people,
    Map<String, String>? photos,
  }) => ProjectInfo(
    id: id,
    name: name ?? this.name,
    description: description ?? this.description,
    color: color ?? this.color,
    confidential: confidential ?? this.confidential,
    start: start ?? this.start,
    target: target ?? this.target,
    ownerId: ownerId ?? this.ownerId,
    alternateId: alternateId == null ? this.alternateId : alternateId(),
    workspaceId: workspaceId,
    members: members ?? this.members,
    myRole: myRole,
    permissions: permissions,
    invites: invites ?? this.invites,
    people: people ?? this.people,
    photos: photos ?? this.photos,
  );
}

/// What Edit project sends. A null field stays as it is.
class ProjectChange {
  const ProjectChange({
    this.name,
    this.description,
    this.start,
    this.target,
    this.confidential,
    this.color,
    this.ownerId,
    this.alternateId,
  });
  final String? name, description, color, ownerId, alternateId;
  final DateTime? start, target;
  final bool? confidential;
}

/// A project with its plan, as [me] sees it, and the dates and health
/// worked out from them.
class ProjectDetail {
  ProjectDetail({
    required this.info,
    required this.plan,
    required this.me,
    this.admin = false,
  });

  final ProjectInfo info;

  /// Shared by every screen: change a [ProjectPlan.clone], never this.
  final ProjectPlan plan;
  final String me;

  /// Runs the workspace.
  final bool admin;

  late final PlanSchedule schedule = PlanSchedule.of(plan);
  late final PlanHealth health = planHealth(plan, schedule);
  late final MoneySummary budget = money(plan);

  /// The server's permissions win; the role only stands in for them.
  late final ProjectPermissions can =
      info.permissions ??
      ProjectPermissions.forRole(info.myRole ?? info.roleOf(me), admin: admin);
  late final List<String> managers = info.managers;

  String get id => info.id;
  String get name => info.name;
  bool get canManage => can.manage;

  String nameOf(String? id) =>
      id == null || id.isEmpty ? '—' : info.people[id] ?? id;

  /// Their profile photo, when they have one.
  String? photoOf(String? id) => id == null ? null : info.photos[id];

  /// The first name, for tight lines.
  String firstName(String? id) => nameOf(id).split(' ').first;

  /// Who may be given work: everyone but viewers, plus whoever has some.
  late final List<String> team = {
    for (final m in info.members)
      if (info.roleOf(m.userId) != 'viewer') m.userId,
    if (info.ownerId.isNotEmpty) info.ownerId,
    for (final t in plan.tasks)
      if (t.owner.isNotEmpty) t.owner,
    for (final d in plan.deliverables)
      if (d.owner.isNotEmpty) d.owner,
  }.toList();

  /// The deliverables I may add tasks to: any for a manager, my own for a
  /// team lead. A closed project takes no new work.
  late final List<Deliverable> addable = plan.closed
      ? const []
      : [
          for (final d in plan.deliverables)
            if (!d.cancelled && (can.manage || (can.lead && d.owner == me))) d,
        ];

  /// Whether I may move [t]: managers any task, its owner their own.
  bool mayMove(PlanTask t) => !plan.closed && (can.manage || t.owner == me);

  /// Whether I may change what [t] is: a manager, or the team lead whose
  /// deliverable it belongs to.
  bool mayEdit(PlanTask t) =>
      can.manage || (can.lead && plan.deliverable(t.deliverable)?.owner == me);

  bool mayReview(Deliverable d) =>
      plan.canReview(d, me, managers, manage: can.manage);
  bool maySubmit(Deliverable d) => plan.canSubmit(d, me, manage: can.manage);
  List<String> confirmersOf(Deliverable d) => plan.confirmersOf(d, managers);
  List<String> stillToConfirm(Deliverable d) =>
      plan.stillToConfirm(d, managers);

  ProjectDetail withPlan(ProjectPlan next) =>
      ProjectDetail(info: info, plan: next, me: me, admin: admin);
  ProjectDetail withInfo(ProjectInfo next) =>
      ProjectDetail(info: next, plan: plan, me: me, admin: admin);

  PlanEditor editor(ProjectPlan copy) =>
      PlanEditor(copy, me: me, managers: managers, nameOf: nameOf);
}

enum PriorityKind { blocked, review, overdue, decision }

typedef PriorityAction = ({
  PriorityKind kind,
  String name,
  Deliverable? deliverable,
  PlanTask? task,
  ProjectDecision? decision,
});

/// What needs someone now: blocked work, reviews, late tasks and decisions.
List<PriorityAction> priorityActions(ProjectDetail p, {DateTime? asOf}) {
  final now = asOf ?? today();
  PriorityAction action(
    PriorityKind kind,
    String name, {
    Deliverable? deliverable,
    PlanTask? task,
    ProjectDecision? decision,
  }) => (
    kind: kind,
    name: name,
    deliverable: deliverable,
    task: task,
    decision: decision,
  );
  return [
    for (final t in p.plan.tasks)
      if (t.state == PlanTaskState.blocked)
        action(PriorityKind.blocked, t.title, task: t),
    for (final d in p.plan.deliverables)
      if (d.state == DeliverableState.submitted)
        action(PriorityKind.review, d.name, deliverable: d),
    for (final t in p.plan.tasks)
      if (t.open && (p.schedule[t.id]?.end.isBefore(now) ?? false))
        action(PriorityKind.overdue, t.title, task: t),
    for (final d in p.plan.decisions)
      if (!d.decided) action(PriorityKind.decision, d.title, decision: d),
  ];
}

ProjectHealth _cardHealth(OverallHealth h) => switch (h) {
  OverallHealth.red => ProjectHealth.offTrack,
  OverallHealth.amber => ProjectHealth.atRisk,
  OverallHealth.green => ProjectHealth.onTrack,
  OverallHealth.notAssessed => ProjectHealth.notAssessed,
  OverallHealth.needsUpdate => ProjectHealth.needsUpdate,
  OverallHealth.complete => ProjectHealth.complete,
  OverallHealth.closed => ProjectHealth.closed,
};

/// Reasons that say nothing is wrong.
const _calm = {'onBaseline', 'onCommitted', 'noBlockers'};

/// [item] with the figures its plan gives, so a card says the same as the
/// project page.
ProjectItem cardWithPlan(ProjectItem item, ProjectPlan plan) {
  final schedule = PlanSchedule.of(plan);
  final next = plan.nextMilestone;
  final due = next == null ? null : plan.milestoneReference(next);
  final health = planHealth(plan, schedule);
  int percent(double? share) => ((share ?? 0) * 100).round();
  return ProjectItem(
    id: item.id,
    name: item.name,
    owner: item.owner,
    ownerId: item.ownerId,
    color: item.color,
    createdAt: item.createdAt,
    updatedAt: item.updatedAt,
    outcome: plan.outcome.trim().isEmpty ? item.outcome : plan.outcome,
    health: _cardHealth(health.overall),
    reason:
        [
          ...health.scheduleReasons,
          ...health.qualityReasons,
        ].where((r) => !_calm.contains(r.key)).firstOrNull ??
        health.note,
    mode: plan.mode,
    draft: plan.draft,
    migrated: plan.migrated,
    progress: percent(taskProgress(plan).share),
    accepted: percent(deliveryProgress(plan).share),
    milestone: next == null || due == null
        ? null
        : ProjectMilestone(
            next.name,
            due,
            forecast: plan.milestoneForecast(next, schedule),
          ),
  );
}
