import 'dart:math' as math;

import 'package:intl/intl.dart';

import 'plan_schedule.dart';
import 'project_automations.dart';
import 'project_money.dart';
import 'project_plan.dart';
import 'project_roles.dart';
import 'rescue_rules.dart';
import 'work_calendar.dart';

part 'plan_editor_controls.dart';
part 'plan_editor_review.dart';
part 'plan_editor_team.dart';

/// Changes a copy of a plan as [me], recording each change in the plan's
/// own English history the way the web app does.
class PlanEditor {
  PlanEditor(
    this.plan, {
    required this.me,
    this.managers = const [],
    this.nameOf = _id,
  });

  static String _id(String id) => id;

  final ProjectPlan plan;

  /// The signed-in person's id, and every project manager's.
  final String me;
  final List<String> managers;
  final String Function(String id) nameOf;

  void _log(String text) => plan.log(me, text);

  // ── Deliverables, tasks and milestones ──────────────────────────────

  Deliverable _newDeliverable(
    String name,
    String owner, {
    String accept = '',
    String? phase,
  }) => Deliverable(
    id: newPlanId('d'),
    name: name,
    owner: owner,
    reviewer:
        pickReviewer(owner, plan.acceptOwner, managers) ??
        (plan.acceptOwner.isEmpty ? owner : plan.acceptOwner),
    accept: accept,
    phase: phase,
  );

  /// Adds a deliverable with a first task, and a milestone when the plan
  /// has none. [taskTitle] names that task.
  String addDeliverable({
    required String name,
    required String owner,
    required String taskTitle,
    String accept = '',
  }) {
    final d = _newDeliverable(name.trim(), owner, accept: accept.trim());
    plan.deliverables.add(d);
    plan.tasks.add(
      PlanTask(
        id: newPlanId('t'),
        title: taskTitle,
        deliverable: d.id,
        owner: owner,
        duration: 2,
        effort: 8,
        start: today(),
      ),
    );
    if (plan.milestones.isEmpty) {
      plan.milestones.add(
        PlanMilestone(
          id: newPlanId('m'),
          name: d.name,
          date: addWorkingDays(today(), 2),
          deliverables: [d.id],
        ),
      );
    }
    _log('Deliverable added: ${d.name}');
    return d.id;
  }

  void addMilestone({
    required String name,
    required DateTime date,
    List<String> deliverables = const [],
  }) {
    plan.milestones.add(
      PlanMilestone(
        id: newPlanId('m'),
        name: name.trim(),
        date: dayOf(date),
        deliverables: [...deliverables],
      ),
    );
    _log('Milestone added: ${name.trim()}');
  }

  /// Adds a one-day task. With no [deliverable] to put it under, one named
  /// [project] is made first. New work on an accepted deliverable means its
  /// approval no longer covers it.
  void addTask({
    required String title,
    required String? deliverable,
    required String owner,
    String project = '',
  }) {
    var d = plan.deliverable(deliverable);
    if (d == null) {
      d = _newDeliverable(project, me);
      plan.deliverables.add(d);
    }
    plan.tasks.add(
      PlanTask(
        id: newPlanId('t'),
        title: title.trim(),
        deliverable: d.id,
        owner: owner,
        effort: 4,
        start: today(),
        history: [PlanNote.today('Created')],
      ),
    );
    if (d.state == DeliverableState.accepted) {
      d.version++;
      d.state = DeliverableState.changed;
    }
    _log('Task added: ${title.trim()}');
  }

  void moveTask(String id, PlanTaskState to) {
    final t = plan.task(id)!;
    t.note('${t.state.name} → ${to.name}');
    t.state = to;
    if (to != PlanTaskState.blocked) t.blocker = null;
    _log('${t.title}: ${to.name}');
  }

  void blockTask(String id, TaskBlocker blocker) {
    final t = plan.task(id)!
      ..state = PlanTaskState.blocked
      ..blocker = blocker
      ..note('Blocked: ${blocker.reason}');
    _log('Blocked: ${t.title} — ${blocker.reason}');
  }

  /// A manager lets a task start before the work it waits for is done.
  void startEarly(String id, PlanTaskState to, String reason) {
    final t = plan.task(id)!;
    t
      ..earlyStart = (by: me, at: isoDay(today()), reason: reason)
      ..note('Allowed to start early: $reason')
      ..note('${t.state.name} → ${to.name}')
      ..state = to
      ..blocker = null;
    _log('${t.title} started early: $reason');
  }

  void renameTask(String id, String title) {
    final t = plan.task(id)!;
    final was = t.title;
    t
      ..note('title: $was → $title')
      ..title = title;
    _log('$was: title changed');
  }

  void giveTask(String id, String owner) {
    final t = plan.task(id)!;
    t
      ..note('owner: ${nameOf(t.owner)} → ${nameOf(owner)}')
      ..owner = owner;
    _log('${t.title}: owner changed');
  }

  void setDuration(String id, int days) {
    final t = plan.task(id)!;
    final to = math.max(1, days);
    t
      ..note('duration: ${t.duration} → $to')
      ..duration = to;
    _log('${t.title}: duration changed');
  }

  /// Makes [id] wait for [before]. Check [cycleIfLinked] first.
  void linkTask(String id, String before) {
    final t = plan.task(id)!;
    t.deps = [...t.deps, waitFor(before)];
    _log('${t.title}: waits for ${plan.task(before)?.title ?? before}');
  }

  void unlinkTask(String id, String before) {
    final t = plan.task(id)!;
    t.deps = [
      for (final d in t.deps)
        if (d.id != before) d,
    ];
    _log(
      '${t.title}: no longer waits for ${plan.task(before)?.title ?? before}',
    );
  }

  void removeTask(String id) {
    final title = plan.task(id)!.title;
    plan.tasks = [
      for (final t in plan.tasks)
        if (t.id != id) t,
    ];
    for (final t in plan.tasks) {
      t.deps = [
        for (final d in t.deps)
          if (d.id != id) d,
      ];
    }
    _log('Task removed: $title');
  }

  void tickChecklist(String id, int index, bool done) =>
      plan.task(id)!.checklist[index].done = done;

  void addChecklistItem(String id, String text) =>
      plan.task(id)!.checklist.add(ChecklistItem(text.trim()));

  void comment(String id, String text) {
    plan.task(id)!.comments.add((
      who: me,
      at: isoDay(today()),
      text: text.trim(),
    ));
    _log('Comment added');
  }

  // ── The project itself ──────────────────────────────────────────────

  void publish() {
    plan.draft = false;
    _log('Plan published');
  }

  /// A new start moves the work and the deadlines with it.
  void editDetails({required String outcome, required DateTime start}) {
    plan
      ..moveStart(dayOf(start))
      ..outcome = outcome;
    _log('Project details changed');
  }

  void changeMode(String to) {
    final from = plan.mode;
    plan.mode = to;
    _log('Mode changed $from → $to');
  }

  /// Closes the project. [exception] says why work is still open.
  void close({
    String lesson = '',
    String followup = '',
    String exception = '',
  }) {
    final why = exception.trim();
    plan
      ..closed = true
      ..closedAt = today()
      ..closeout = (
        lesson: lesson.trim(),
        followup: followup.trim(),
        exception: why.isEmpty ? null : why,
      );
    _log('Project closed${why.isEmpty ? '' : ' with exception: $why'}');
  }

  void reopen(String reason) {
    plan.closed = false;
    _log('Reopened: ${reason.trim()}');
  }

  /// Keeps an uploaded file with the plan; the same name is a new version.
  void addFile({required String name, String? fileId, String? url}) {
    final i = plan.files.indexWhere((f) => f.name == name);
    final kept = {'name': name, 'file_id': ?fileId, 'url': ?url};
    final at = isoDay(today());
    if (i < 0) {
      plan.files.add(
        PlanFile({
          'id': newPlanId('f'),
          ...kept,
          'version': 1,
          'by': me,
          'at': at,
        }),
      );
    } else {
      final was = plan.files[i];
      plan.files[i] = PlanFile({
        ...was.rest,
        ...kept,
        'version': was.version + 1,
        'at': at,
      });
    }
    _log('File uploaded: $name');
  }
}

/// Money as the plan's history words it.
String _naira(double n) => NumberFormat.currency(
  locale: 'en_NG',
  symbol: '₦',
  decimalDigits: 0,
).format(n.round());
