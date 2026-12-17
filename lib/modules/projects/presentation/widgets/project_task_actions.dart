import '../../../../router/tms_routes.dart';
import '../../../tasks/application/tasks_controller.dart';
import '../../../tasks/data/tasks_repository.dart';
import 'project_form.dart';
import 'project_ui.dart';

/// Moves a task. Work that waits for something unfinished stays put; a
/// project manager is asked why it should start early.
Future<bool> moveProjectTask(
  BuildContext context,
  WidgetRef ref,
  ProjectDetail p,
  PlanTask task,
  PlanTaskState to,
) async {
  if (p.plan.closed) {
    designToast(context, context.tr('project.ts.closed_note'));
    return false;
  }
  if (p.plan.startBlocked(task, to)) {
    if (p.can.manage) return showEarlyForm(context, ref, p, task, to);
    designToast(
      context,
      context.tr(
        'project.ts.held_toast',
        namedArgs: {'name': p.plan.waitingOn(task).first.title},
      ),
    );
    return false;
  }
  return saveProject(
    context,
    ref,
    p.id,
    (e) => e.moveTask(task.id, to),
    done: _moved(context, task, to),
    undo: true,
  );
}

String _moved(BuildContext context, PlanTask task, PlanTaskState to) =>
    context.tr(
      'project.moved_to',
      namedArgs: {'name': task.title, 'state': taskStateName(context, to)},
    );

/// A project manager lets a task start before the work it waits for is
/// done. The reason stays in its history.
Future<bool> showEarlyForm(
  BuildContext context,
  WidgetRef ref,
  ProjectDetail p,
  PlanTask task,
  PlanTaskState to,
) {
  final done = _moved(context, task, to);
  return showPlanForm(
    context,
    ref,
    p.id,
    title: context.tr('project.ts.early_title'),
    hint: context.tr(
      'project.ts.early_hint',
      namedArgs: {
        'name': task.title,
        'list': p.plan.waitingOn(task).map((t) => t.title).join(', '),
      },
    ),
    fields: [
      FormFieldSpec.text(
        'reason',
        context.tr('project.f.reason'),
        required: true,
      ),
    ],
    button: context.tr('project.ts.start_early'),
    change: (e, v) => e.startEarly(task.id, to, v.text('reason')),
    done: (_) => done,
  );
}

/// What stops a task, who can help and when to check again.
Future<bool> showBlockForm(
  BuildContext context,
  WidgetRef ref,
  ProjectDetail p,
  PlanTask task,
) {
  // Only say they were asked when the blocker rule is on; otherwise nobody
  // is told automatically.
  final done = p.plan.automations['AUTO-03'] == true
      ? 'project.bk.done'
      : 'project.bk.done_quiet';
  return showPlanForm(
    context,
    ref,
    p.id,
    title: context.tr('project.bk.title'),
    hint: context.tr('project.bk.hint'),
    fields: [
      FormFieldSpec.text(
        'reason',
        context.tr('project.bk.reason'),
        hint: context.tr('project.bk.reason_ph'),
        required: true,
      ),
      FormFieldSpec.text('help', context.tr('project.bk.help')),
      FormFieldSpec.choice(
        'owner',
        context.tr('project.bk.helper'),
        personChoices(p, p.plan.acceptOwner),
        p.plan.acceptOwner.isEmpty ? p.me : p.plan.acceptOwner,
      ),
      FormFieldSpec.date(
        'check',
        context.tr('project.bk.check'),
        addWorkingDays(today(), 1),
      ),
      if (!p.plan.simple)
        FormFieldSpec.check('release', context.tr('project.bk.release')),
    ],
    button: context.tr('project.bk.submit'),
    change: (e, v) => e.blockTask(
      task.id,
      TaskBlocker(
        reason: v.text('reason'),
        help: v.text('help'),
        owner: v.text('owner'),
        check: v.date('check'),
        releaseBlocking: v.check('release'),
      ),
    ),
    done: (v) =>
        context.tr(done, namedArgs: {'name': p.firstName(v.text('owner'))}),
    undo: true,
  );
}

/// The team as `(id, name)`, with [also] when they aren't on it any more.
List<(String, String)> personChoices(ProjectDetail p, [String also = '']) => [
  for (final id in {
    ...p.team,
    if (also.isNotEmpty) also,
    if (p.team.isEmpty) p.me,
  })
    (id, p.nameOf(id)),
];

/// Opens the real task behind a plan row. The row's own id belongs to the
/// plan, so the task is found by `task_id`, or for older rows by its title
/// and owner.
Future<void> openPlanTask(
  BuildContext context,
  WidgetRef ref,
  ProjectDetail p,
  PlanTask task,
) async {
  final tasks = ref.read(tasksRepositoryProvider);
  final opened = ref.read(openedTaskProvider.notifier);
  try {
    final item = switch (task.taskId) {
      final id? => await tasks.byId(id),
      null => await tasks.planTask(
        projectId: p.id,
        title: task.title,
        owner: task.owner,
      ),
    };
    if (!context.mounted) return;
    if (item == null) {
      designToast(context, context.tr('project.ts.not_found'));
      return;
    }
    opened.open(item);
    TmsRoute.task.open(context);
  } on Object catch (error) {
    if (context.mounted) projectError(context, error);
  }
}
