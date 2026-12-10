import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/environment.dart';
import '../../authentication/application/account_session.dart';
import '../../tasks/application/tasks_controller.dart';
import '../../workspace/application/workspace_preview.dart';
import '../data/project_members_repository.dart';
import '../data/projects_repository.dart';
import '../domain/project.dart';
import '../domain/project_members.dart';
import '../domain/project_templates.dart';
import '../domain/project_wizard.dart';
import 'projects_controller.dart';

/// Workspace people for the wizard's owner, approver and role pickers.
final projectPeopleProvider =
    FutureProvider.autoDispose<List<ProjectCandidate>>(
      (ref) => guardSession(
        ref,
        () => ref.watch(projectMembersRepositoryProvider).workspacePeople(),
      ),
      retry: (_, _) => null,
    );

/// The wizard's steps, in order.
enum NewProjectStep { outcome, template, customise, people, preview }

/// Why the wizard can't move on yet.
enum NewProjectIssue { nameTooShort, pickTemplate, fixTemplate }

class NewProjectDraft {
  const NewProjectDraft({
    required this.owner,
    required this.accept,
    required this.start,
    this.step = NewProjectStep.outcome,
    this.name = '',
    this.outcome = '',
    this.due,
    this.roles = const {},
    this.base,
    this.template,
    this.customised = false,
    this.busy = false,
  });

  final NewProjectStep step;
  final String name, outcome, owner, accept;
  final DateTime start;
  final DateTime? due;

  /// The person chosen for each of the template's roles.
  final Map<String, String> roles;

  /// The picked template, and the copy being customised.
  final ProjectTemplate? base, template;
  final bool customised, busy;

  List<TemplateIssue> get issues =>
      template == null ? const [] : templateIssues(template!);

  bool get canPublish =>
      name.trim().length >= 2 && template != null && issues.isEmpty && !busy;

  NewProjectDraft copyWith({
    NewProjectStep? step,
    String? name,
    String? outcome,
    String? owner,
    String? accept,
    DateTime? start,
    DateTime? Function()? due,
    Map<String, String>? roles,
    ProjectTemplate? base,
    ProjectTemplate? template,
    bool? customised,
    bool? busy,
  }) => NewProjectDraft(
    step: step ?? this.step,
    name: name ?? this.name,
    outcome: outcome ?? this.outcome,
    owner: owner ?? this.owner,
    accept: accept ?? this.accept,
    start: start ?? this.start,
    due: due == null ? this.due : due(),
    roles: roles ?? this.roles,
    base: base ?? this.base,
    template: template ?? this.template,
    customised: customised ?? this.customised,
    busy: busy ?? this.busy,
  );
}

/// A template for the next New project wizard to start from, such as the
/// one picked in a family plan before opening the full planner. The wizard
/// takes it once.
final newProjectSeedProvider = NotifierProvider<NewProjectSeed, String?>(
  NewProjectSeed.new,
);

class NewProjectSeed extends Notifier<String?> {
  @override
  String? build() => null;
  void set(String? key) => state = key;
}

final newProjectProvider =
    NotifierProvider.autoDispose<NewProjectController, NewProjectDraft>(
      NewProjectController.new,
    );

class NewProjectController extends Notifier<NewProjectDraft> {
  /// My person id: my account in live mode, my name in the preview.
  String get me {
    if (ref.read(environmentProvider).isLive) {
      return ref.read(accountSessionProvider)?.id ?? '';
    }
    final preview = ref.read(workspacePreviewProvider);
    return '${preview.firstName} ${preview.lastName}';
  }

  @override
  NewProjectDraft build() {
    final now = DateTime.now();
    final draft = NewProjectDraft(
      owner: me,
      accept: me,
      start: DateTime(now.year, now.month, now.day),
    );
    final seed = ref.read(newProjectSeedProvider);
    if (seed == null) return draft;
    // Another provider can't change while this one starts, so the seed is
    // cleared just after.
    Future.microtask(() => ref.read(newProjectSeedProvider.notifier).set(null));
    final t = [
      ...familyTemplates,
      ...businessTemplates,
      ...gigTemplates,
      ...churchTemplates,
    ].where((t) => t.key == seed).firstOrNull;
    return t == null
        ? draft
        : draft.copyWith(base: t, template: t.withMode('Simple'));
  }

  void setName(String v) => state = state.copyWith(name: v);
  void setOutcome(String v) => state = state.copyWith(outcome: v);
  void setOwner(String id) => state = state.copyWith(owner: id);
  void setAccept(String id) => state = state.copyWith(accept: id);
  void setDue(DateTime? date) => state = state.copyWith(due: () => date);
  void setStart(DateTime date) => state = state.copyWith(start: date);
  void setRole(String role, String person) =>
      state = state.copyWith(roles: {...state.roles, role: person});

  /// Starts from [t]. Like the web app, the copy starts in Simple mode.
  void pick(ProjectTemplate t) => state = state.copyWith(
    base: t,
    template: t.withMode('Simple'),
    customised: false,
    roles: const {},
  );

  /// Changes the customised copy.
  void edit(ProjectTemplate Function(ProjectTemplate t) change) {
    final t = state.template;
    if (t == null) return;
    state = state.copyWith(template: change(t), customised: true);
  }

  /// Renames a role everywhere it's used, keeping who plays it.
  void renameRole(String from, String to) {
    final roles = {...state.roles};
    if (roles.remove(from) case final person?) roles[to] = person;
    state = state.copyWith(roles: roles);
    edit(
      (t) => t.copyWith(
        roles: [for (final r in t.roles) r == from ? to : r],
        deliverables: [
          for (final d in t.deliverables)
            d.role == from ? d.copyWith(role: to) : d,
        ],
      ),
    );
  }

  void setMode(String mode) => edit((t) => t.withMode(mode));

  /// Puts back the template as picked.
  void reset() {
    final base = state.base;
    if (base == null) return;
    state = state.copyWith(
      template: base.withMode('Simple'),
      customised: false,
    );
  }

  /// Moves on, or says what's missing first.
  NewProjectIssue? next() {
    final issue = switch (state.step) {
      NewProjectStep.outcome when state.name.trim().length < 2 =>
        NewProjectIssue.nameTooShort,
      NewProjectStep.template when state.template == null =>
        NewProjectIssue.pickTemplate,
      NewProjectStep.customise when state.issues.isNotEmpty =>
        NewProjectIssue.fixTemplate,
      _ => null,
    };
    if (issue == null && state.step != NewProjectStep.preview) {
      state = state.copyWith(step: NewProjectStep.values[state.step.index + 1]);
    }
    return issue;
  }

  void back() {
    if (state.step.index == 0) return;
    state = state.copyWith(step: NewProjectStep.values[state.step.index - 1]);
  }

  /// Goes back to a step already passed.
  void goTo(NewProjectStep step) {
    if (step.index < state.step.index) state = state.copyWith(step: step);
  }

  PlanInputs _inputs(String templateName) => PlanInputs(
    owner: state.owner,
    accept: state.accept,
    start: state.start,
    outcome: state.outcome,
    roles: state.roles,
    due: state.due,
    activityName: templateName,
  );

  var _ids = 0;
  String _id(String prefix) =>
      '$prefix${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}'
      '${(_ids++).toRadixString(36)}';

  /// The plan as it will be created, for the Preview step.
  BuiltPlan? preview(String templateName) {
    final t = state.template;
    if (t == null || state.issues.isNotEmpty) return null;
    return buildPlan(t, _inputs(templateName), newId: _id);
  }

  /// Creates the project with its plan; [draft] keeps it unpublished.
  Future<ProjectItem?> publish({
    required bool draft,
    required String templateName,
  }) async {
    final t = state.template;
    if (t == null || !state.canPublish) return null;
    state = state.copyWith(busy: true);
    try {
      final built = buildPlan(
        t,
        _inputs(templateName),
        newId: _id,
        draft: draft,
      );
      var target = state.due ?? built.finish;
      if (target.isBefore(state.start)) target = state.start;
      final project = await guardSession(
        ref,
        () => ref
            .read(projectsRepositoryProvider)
            .createWithPlan(
              NewProjectRequest(
                name: state.name,
                description: state.outcome,
                ownerId: state.owner,
                memberIds: {
                  state.accept,
                  for (final r in t.roles) state.roles[r] ?? state.owner,
                }.where((id) => id != state.owner).toList(),
                start: state.start,
                target: target,
                plan: built.plan,
                draft: draft,
              ),
            ),
      );
      ref
        ..invalidate(projectsProvider)
        ..invalidate(taskOptionsProvider);
      return project;
    } finally {
      if (ref.mounted) state = state.copyWith(busy: false);
    }
  }
}
