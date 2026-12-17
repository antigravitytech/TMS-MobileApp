import 'dart:convert';

import 'project_plan.dart';

/// The roles a project in [mode] offers, as on the web. More detailed
/// modes add more; someone keeps a role the mode no longer lists.
List<String> projectRolesFor(String mode, [String? current]) {
  final roles = switch (mode) {
    'Advanced' => const [
      'project_manager',
      'sponsor',
      'reviewer',
      'team_lead',
      'finance',
      'member',
      'viewer',
    ],
    'Intermediate' => const [
      'project_manager',
      'reviewer',
      'team_lead',
      'member',
      'viewer',
    ],
    _ => const ['project_manager', 'member', 'viewer'],
  };
  return current == null || roles.contains(current)
      ? roles
      : [...roles, current];
}

/// What someone may do on a project. The server's answer wins; the role
/// table only stands in while a response lacks it.
class ProjectPermissions {
  const ProjectPermissions({
    this.manage = false,
    this.invite = false,
    this.lead = false,
    this.decide = false,
    this.seeMoney = false,
    this.editMoney = false,
  });

  factory ProjectPermissions.forRole(String? role, {bool admin = false}) {
    final manage = admin || role == 'project_manager';
    return ProjectPermissions(
      manage: manage,
      invite: manage,
      lead: manage || role == 'team_lead',
      decide: manage || role == 'sponsor',
      seeMoney: manage || role == 'sponsor' || role == 'finance',
      editMoney: manage || role == 'finance',
    );
  }

  static ProjectPermissions? fromJson(Object? v) => v is! Map
      ? null
      : ProjectPermissions(
          manage: v['can_manage'] == true,
          invite: v['can_invite'] == true,
          lead: v['can_lead'] == true,
          decide: v['can_decide'] == true,
          seeMoney: v['can_see_money'] == true,
          editMoney: v['can_edit_money'] == true,
        );

  static const all = ProjectPermissions(
    manage: true,
    invite: true,
    lead: true,
    decide: true,
    seeMoney: true,
    editMoney: true,
  );

  final bool manage, invite, lead, decide, seeMoney, editMoney;
}

/// Who should review work owned by [owner]: the person who confirms the
/// project, then another manager. Null when there is nobody else.
String? pickReviewer(String owner, String? accepts, List<String> managers) => [
  ?accepts,
  ...managers,
].where((id) => id.isNotEmpty && id != owner).firstOrNull;

extension PlanReviews on ProjectPlan {
  /// Everyone who confirms the project's work, unless a deliverable names
  /// its own people.
  List<String> get confirmers => [
    ...{
      if (acceptOwners.isNotEmpty) ...acceptOwners else acceptOwner,
    }.where((id) => id.isNotEmpty),
  ];

  /// Everyone must accept. A Simple project only ever needs one person.
  bool get needsEveryone => acceptRule == 'all' && !simple;

  /// Who confirms [d]: its own people, else the project's, else a manager.
  /// Never its owner, unless they work alone.
  List<String> confirmersOf(Deliverable d, List<String> managers) {
    final named = d.reviewers.isNotEmpty
        ? d.reviewers
        : acceptOwners.isNotEmpty
        ? acceptOwners
        : [
            d.reviewer.isNotEmpty && d.reviewer != d.owner
                ? d.reviewer
                : acceptOwner,
          ];
    final others = {
      for (final id in named)
        if (id.isNotEmpty && id != d.owner) id,
    };
    return others.isNotEmpty
        ? [...others]
        : [pickReviewer(d.owner, acceptOwner, managers) ?? d.owner];
  }

  bool hasConfirmed(Deliverable d, String who) =>
      d.approvals.any((a) => a.by == who);

  /// Whose answer is still needed. While any one of them is enough, that is
  /// everyone until somebody answers.
  List<String> stillToConfirm(Deliverable d, List<String> managers) => [
    for (final id in confirmersOf(d, managers))
      if (!hasConfirmed(d, id)) id,
  ];

  /// Whether [me] can accept or return [d]: anyone asked to, or a manager
  /// standing in so work never gets stuck.
  bool canReview(
    Deliverable d,
    String me,
    List<String> managers, {
    required bool manage,
  }) {
    final asked = confirmersOf(d, managers);
    if (d.owner == me) return asked.contains(me);
    final left = stillToConfirm(d, managers);
    return left.contains(me) ||
        (manage && (!asked.contains(me) || left.isEmpty));
  }

  /// Records [me] accepting. True when that settles it: one was enough,
  /// everyone has answered, or a manager stood in.
  bool confirm(Deliverable d, String me, List<String> managers, String at) {
    final asked = confirmersOf(d, managers);
    d.approvals = [
      for (final a in d.approvals)
        if (a.by != me) a,
      (by: me, at: at),
    ];
    return !needsEveryone ||
        !asked.contains(me) ||
        asked.every((id) => hasConfirmed(d, id));
  }

  bool canSubmit(Deliverable d, String me, {required bool manage}) =>
      manage ||
      d.owner == me ||
      tasks.any((t) => t.deliverable == d.id && t.owner == me);

  /// The unfinished tasks [t] waits for.
  List<PlanTask> waitingOn(PlanTask t) => [
    for (final d in t.deps)
      if (task(d.id) case final before? when before.open) before,
  ];

  /// Moving [t] to [to] is held until the earlier work is done, unless a
  /// manager let it start early.
  bool startBlocked(PlanTask t, PlanTaskState to) =>
      (to == PlanTaskState.doing || to == PlanTaskState.done) &&
      (t.state == PlanTaskState.todo || t.state == PlanTaskState.blocked) &&
      t.earlyStart == null &&
      waitingOn(t).isNotEmpty;
}

bool _same(Object? a, Object? b) => jsonEncode(a) == jsonEncode(b);

/// [t] without the fields its own owner may change.
Json _fixedFields(PlanTask t) => t.toJson()
  ..removeWhere(
    (key, _) => const {
      'state',
      'blocker',
      'checklist',
      'comments',
      'history',
    }.contains(key),
  );

/// The one task of [me]'s that [after] changes, when that's all it changes.
/// Such an edit is saved on its own, which needs no rights on the plan.
PlanTask? ownTaskEdit(ProjectPlan before, ProjectPlan after, String me) {
  Json others(ProjectPlan p) => p.toJson()
    ..remove('tasks')
    ..remove('activity')
    ..remove('version');
  if (before.tasks.length != after.tasks.length) return null;
  final changed = [
    for (final (i, t) in after.tasks.indexed)
      if (!_same(t.toJson(), before.tasks[i].toJson())) (before.tasks[i], t),
  ];
  if (changed.length != 1) return null;
  final (was, now) = changed.single;
  if (was.id != now.id || was.owner != me || now.owner != me) return null;
  if (!_same(_fixedFields(was), _fixedFields(now))) return null;
  return _same(others(before), others(after)) ? now : null;
}

/// Every change request that differs is about money.
bool _onlyCosts(ProjectPlan before, ProjectPlan after) {
  final was = {for (final c in before.changes) c.id: c};
  return before.changes.length <= after.changes.length &&
      after.changes.every(
        (c) => _same(c.toJson(), was[c.id]?.toJson()) || c.cost != 0,
      );
}

/// Whether someone with [can] may save [after] in place of [before], by the
/// same rules as the server.
bool planWriteAllowed(
  ProjectPermissions can,
  String me,
  ProjectPlan before,
  ProjectPlan after,
) {
  if (can.manage) return true;
  final a = before.toJson(), b = after.toJson();
  // Approving a change applies it, so a sponsor's save may touch the work.
  final approves =
      can.decide &&
      after.changes.any(
        (c) =>
            c.status == ChangeStatus.approved &&
            before.changes.any(
              (x) => x.id == c.id && x.status == ChangeStatus.pending,
            ),
      );
  bool mine(PlanTask? t) =>
      t != null && can.lead && before.deliverable(t.deliverable)?.owner == me;
  bool taskAllowed(String id) {
    final was = before.task(id), now = after.task(id);
    if (_same(was?.toJson(), now?.toJson())) return true;
    final sameEarly = was?.earlyStart == now?.earlyStart;
    if ((was == null || mine(was)) && (now == null || mine(now)) && sameEarly) {
      return true;
    }
    return was != null &&
        now != null &&
        was.owner == me &&
        now.owner == me &&
        _same(_fixedFields(was), _fixedFields(now));
  }

  return {...a.keys, ...b.keys}.every((key) {
    if (key == 'version' || key == 'activity' || _same(a[key], b[key])) {
      return true;
    }
    return switch (key) {
      'budget' when can.editMoney || approves => true,
      'changes' || 'gates' || 'decisions' when can.decide => true,
      // Once a cost baseline is approved, the budget moves by a change.
      'changes' when can.editMoney => _onlyCosts(before, after),
      'tasks' ||
      'deliverables' ||
      'milestones' ||
      'baselines' when approves => true,
      'tasks' => {
        for (final t in [...before.tasks, ...after.tasks]) t.id,
      }.every(taskAllowed),
      _ => false,
    };
  });
}
