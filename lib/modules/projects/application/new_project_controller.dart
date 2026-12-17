import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/environment.dart';
import '../../authentication/application/account_session.dart';
import '../../tasks/application/tasks_controller.dart';
import '../../workspace/application/workspace_preview.dart';
import '../data/project_setup_repository.dart';
import '../data/projects_repository.dart';
import '../domain/project.dart';
import '../domain/project_automations.dart';
import '../domain/project_draft.dart';
import '../domain/project_plan.dart' show newPlanId;
import '../domain/project_roles.dart';
import '../domain/project_templates.dart';
import '../domain/project_wizard.dart';
import '../domain/work_calendar.dart';
import '../domain/work_plan.dart';
import 'new_project_state.dart';
import 'project_drafts_controller.dart';
import 'projects_controller.dart';

export '../domain/project_draft.dart';
export 'new_project_state.dart';
export 'project_drafts_controller.dart';

part 'new_project_editing.dart';

final newProjectProvider =
    NotifierProvider.autoDispose<NewProjectController, NewProjectState>(
      NewProjectController.new,
    );

/// The New project wizard. Each change is kept on the device at once and
/// sent to the server a moment later, so nothing typed is ever lost.
class NewProjectController extends Notifier<NewProjectState> {
  static const saveAfter = Duration(milliseconds: 1200);

  late ProjectSetupRepository _repository;
  Timer? _timer;
  ProjectDraft? _pending;
  Future<void> _writing = Future.value(), _sending = Future.value();

  /// The project exists or the draft was discarded: nothing more is kept.
  var _finished = false;

  /// My person id: my account in live mode, my name in the preview.
  String _me() {
    if (ref.read(environmentProvider).isLive) {
      return ref.read(accountSessionProvider)?.id ?? '';
    }
    final preview = ref.read(workspacePreviewProvider);
    return '${preview.firstName} ${preview.lastName}';
  }

  @override
  NewProjectState build() {
    _repository = ref.read(projectSetupRepositoryProvider);
    ref.onDispose(_flush);
    final me = _me();
    final kept = ref.read(continuedDraftProvider);
    final seed = ref.read(newProjectSeedProvider);
    // Another provider can't change while this one starts, so what it was
    // given is cleared just after.
    if (kept != null || seed != null) {
      final draft = ref.read(continuedDraftProvider.notifier);
      final template = ref.read(newProjectSeedProvider.notifier);
      Future.microtask(() {
        draft.set(null);
        template.set(null);
      });
    }
    if (kept != null) {
      return NewProjectState(kept, me: me, saved: DraftSaved.server);
    }
    final base = builtInTemplate(seed);
    return NewProjectState(
      ProjectDraft(
        id: newPlanId('pd_'),
        owner: me,
        start: today(),
        color: projectColors.first,
        team: [(id: me, role: 'project_manager', title: '')],
        confirmers: [me],
        base: base,
        plan: base?.toEdit(),
      ),
      me: me,
    );
  }

  ProjectDraft get current => state.draft;

  /// Applies [change] and keeps the draft.
  void change(ProjectDraft Function(ProjectDraft d) change) {
    final next = change(
      state.draft,
    ).copyWith(updatedAt: DateTime.now().toUtc().toIso8601String());
    state = state.copyWith(draft: next, saved: DraftSaved.saving);
    if (_finished) return;
    _pending = next;
    _writing = _writing.then((_) async {
      if (_finished) return;
      final kept = await _repository.keepDraft(next);
      if (!kept && ref.mounted) {
        state = state.copyWith(saved: DraftSaved.failed);
      }
    });
    _timer?.cancel();
    _timer = Timer(saveAfter, _flush);
  }

  /// Sends what's pending, one at a time, so an older copy never arrives
  /// last.
  void _flush() {
    _timer?.cancel();
    final draft = _pending;
    _pending = null;
    if (draft == null || _finished) return;
    _sending = _sending.then((_) async {
      await _writing;
      if (_finished) return;
      final sent = await _repository.sendDraft(draft);
      if (!ref.mounted || _pending != null) return;
      if (state.saved == DraftSaved.failed && !sent) return;
      state = state.copyWith(
        saved: sent ? DraftSaved.server : DraftSaved.device,
      );
    });
  }

  Future<void> _drop() async {
    _finished = true;
    _timer?.cancel();
    _pending = null;
    await _writing;
    await _sending;
    await _repository.removeDraft(state.draft.id);
  }

  /// Deletes the draft, so the wizard can close.
  Future<void> discard() async {
    state = state.copyWith(busy: true);
    await _drop();
  }

  // ── Moving between steps ────────────────────────────────────────────

  /// Opens [step] when everything before it is ready.
  void goTo(ProjectStep step) {
    if (state.canOpen(step)) change((d) => d.copyWith(step: step.index));
  }

  /// Moves on, or says what's missing first.
  NewProjectIssue? next() {
    if (!state.ready(state.step)) {
      return switch (state.step) {
        ProjectStep.basics when state.badDates => NewProjectIssue.badDates,
        ProjectStep.basics => NewProjectIssue.nameTooShort,
        _ when state.draft.plan == null => NewProjectIssue.pickTemplate,
        _ => NewProjectIssue.fixPlan,
      };
    }
    if (state.step != ProjectStep.review) {
      goTo(ProjectStep.values[state.draft.step + 1]);
    }
    return null;
  }

  void back() {
    if (state.draft.step > 0) {
      goTo(ProjectStep.values[state.draft.step - 1]);
    }
  }

  // ── Creating the project ────────────────────────────────────────────

  /// The work as it will be created at the chosen level, with everyone's
  /// name on it.
  ProjectTemplate? get work {
    final d = state.draft;
    return d.plan?.withPeople(d.owner, d.workers).atLevel(d.mode);
  }

  /// The plan as it will be created, for the last step. Null while the work
  /// still needs fixing.
  BuiltPlan? preview(String templateName, {bool draft = false}) {
    final plan = work;
    if (plan == null || state.issues.isNotEmpty) return null;
    final d = state.draft;
    return buildPlan(
      plan,
      PlanInputs(
        owner: d.owner,
        accept: state.confirmers.first,
        confirmers: state.confirmers,
        everyone: d.everyone,
        managers: state.managers,
        outcome: d.outcome,
        start: d.start,
        due: d.due,
        activityName: d.base == null || d.base!.blank ? '' : templateName,
      ),
      newId: newPlanId,
      draft: draft,
    );
  }

  /// With several people, a deliverable only its own owner would confirm is
  /// stuck. The owners of those.
  List<String> stuck(BuiltPlan built) => state.draft.team.length < 2
      ? const []
      : [
          for (final d in built.document.deliverables)
            if (built.document.confirmersOf(d, state.managers).first == d.owner)
              d.owner,
        ];

  /// Creates and publishes the project. Throws [ProjectNotPublished] when it
  /// exists but its plan couldn't be published; its draft is gone then too.
  Future<void> create(String templateName) async {
    final built = preview(templateName, draft: true);
    if (built == null || state.unfinished != null || state.busy) return;
    final d = state.draft;
    state = state.copyWith(busy: true);
    final link = ref.keepAlive();
    var created = false;
    try {
      final target = d.due ?? built.finish;
      final project = await guardSession(
        ref,
        () => ref
            .read(projectsRepositoryProvider)
            .createWithPlan(
              NewProjectRequest(
                name: d.name,
                description: d.outcome,
                ownerId: d.owner,
                alternateId: state.managers.elementAtOrNull(1),
                members: [
                  for (final m in d.team)
                    (
                      id: m.id,
                      role: m.id == d.owner ? 'project_manager' : m.role,
                      title: m.title.trim(),
                    ),
                ],
                invites: d.invites,
                color: d.color,
                confidential: d.confidential,
                start: d.start,
                target: target.isBefore(d.start) ? d.start : target,
                plan: built.plan,
              ),
            ),
      );
      created = true;
      _created(link.close);
      if (ref.mounted) {
        state = state.copyWith(
          launched: (
            project: project,
            deliverables: built.deliverableCount,
            tasks: built.taskCount,
            people: d.team.length + d.invites.length,
            invites: d.invites.length,
          ),
        );
      }
    } on ProjectNotPublished {
      created = true;
      _created(link.close);
      rethrow;
    } finally {
      if (ref.mounted) state = state.copyWith(busy: false);
      if (!created) link.close();
    }
  }

  /// The project exists from here on, so its draft goes. [release]
  /// lets the wizard go once it has.
  void _created(void Function() release) {
    unawaited(
      _drop().whenComplete(() {
        if (ref.mounted) ref.invalidate(projectDraftsProvider);
        release();
      }),
    );
    ref
      ..invalidate(projectsProvider)
      ..invalidate(projectListProvider)
      ..invalidate(tasksListProvider)
      ..invalidate(taskOptionsProvider);
  }
}
