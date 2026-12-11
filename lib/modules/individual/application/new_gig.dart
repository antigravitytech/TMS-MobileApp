import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/environment.dart';
import '../../authentication/application/account_session.dart';
import '../../projects/application/projects_controller.dart';
import '../../projects/data/projects_repository.dart';
import '../../projects/domain/project.dart';
import '../../projects/domain/project_templates.dart';
import '../../projects/domain/project_wizard.dart';
import '../../tasks/application/tasks_controller.dart';
import '../../workspace/application/workspace_preview.dart';
import 'gigs_controller.dart';

/// A task in a New gig stage, and how many days it takes (1–60).
typedef GigTaskEdit = ({int id, String title, int days});

/// A New gig stage: its name, whether finishing it is a milestone, and its
/// tasks in order.
typedef GigStageEdit = ({
  int id,
  String name,
  bool milestone,
  List<GigTaskEdit> tasks,
});

/// The New gig form, as on the web: a template or blank, a name and what
/// will be delivered, the dates, the people on it, and stages of tasks.
/// Church uses the same form as New programme, with its own templates.
class NewGigState {
  const NewGigState({
    required this.start,
    required this.end,
    this.template,
    this.name = '',
    this.outcome = '',
    this.people = const {},
    this.stages = const [],
    this.busy = false,
  });

  /// The picked template's key; null is Blank.
  final String? template;
  final String name, outcome;
  final DateTime start, end;

  /// Workspace members added to the gig, by user id.
  final Set<String> people;
  final List<GigStageEdit> stages;
  final bool busy;

  /// Tasks with a title; empty ones are left out when the gig is created.
  int get taskCount => stages.fold(
    0,
    (n, s) => n + s.tasks.where((t) => t.title.trim().isNotEmpty).length,
  );

  bool get badDates => end.isBefore(start);

  bool get ready =>
      name.trim().length >= 2 && taskCount > 0 && !badDates && !busy;

  NewGigState copyWith({
    String? Function()? template,
    String? name,
    String? outcome,
    DateTime? start,
    DateTime? end,
    Set<String>? people,
    List<GigStageEdit>? stages,
    bool? busy,
  }) => NewGigState(
    template: template == null ? this.template : template(),
    name: name ?? this.name,
    outcome: outcome ?? this.outcome,
    start: start ?? this.start,
    end: end ?? this.end,
    people: people ?? this.people,
    stages: stages ?? this.stages,
    busy: busy ?? this.busy,
  );
}

/// The template's name and purpose in the current language.
typedef GigTemplateText = ({String name, String purpose});

final newGigProvider = NotifierProvider.autoDispose
    .family<NewGigController, NewGigState, String>(NewGigController.new);

class NewGigController extends Notifier<NewGigState> {
  NewGigController(this.workspaceId);
  final String workspaceId;

  var _ids = 0;
  int _next() => ++_ids;

  /// My person id: my account in live mode, my name in the preview.
  String get me {
    if (ref.read(environmentProvider).isLive) {
      return ref.read(accountSessionProvider)?.id ?? '';
    }
    final preview = ref.read(workspacePreviewProvider);
    return '${preview.firstName} ${preview.lastName}';
  }

  @override
  NewGigState build() {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    return NewGigState(start: today, end: today.add(const Duration(days: 14)));
  }

  /// Starts again from a template, or from one empty milestone stage for
  /// Blank. [stageName] names the blank stage.
  void pick(String? key, GigTemplateText? text, String stageName) {
    final t = [
      ...gigTemplates,
      ...churchTemplates,
    ].where((t) => t.key == key).firstOrNull;
    state = state.copyWith(
      template: () => t?.key,
      name: text?.name ?? '',
      outcome: text?.purpose ?? '',
      stages: t == null
          ? [(id: _next(), name: stageName, milestone: true, tasks: const [])]
          : [
              for (final d in t.deliverables)
                (
                  id: _next(),
                  name: d.name,
                  milestone: d.milestone != null,
                  tasks: [
                    for (final task in d.tasks)
                      (id: _next(), title: task.title, days: task.duration),
                  ],
                ),
            ],
    );
  }

  void setName(String v) => state = state.copyWith(name: v);
  void setOutcome(String v) => state = state.copyWith(outcome: v);
  void setStart(DateTime d) => state = state.copyWith(start: d);
  void setEnd(DateTime d) => state = state.copyWith(end: d);
  void setPeople(Set<String> ids) => state = state.copyWith(people: ids);

  void _stage(int id, GigStageEdit Function(GigStageEdit s) change) =>
      state = state.copyWith(
        stages: [for (final s in state.stages) s.id == id ? change(s) : s],
      );

  void renameStage(int id, String name) => _stage(
    id,
    (s) => (id: s.id, name: name, milestone: s.milestone, tasks: s.tasks),
  );

  void toggleMilestone(int id) => _stage(
    id,
    (s) => (id: s.id, name: s.name, milestone: !s.milestone, tasks: s.tasks),
  );

  /// Removes a stage; the last one stays.
  void removeStage(int id) {
    if (state.stages.length < 2) return;
    state = state.copyWith(
      stages: [
        for (final s in state.stages)
          if (s.id != id) s,
      ],
    );
  }

  void addStage(String name) => state = state.copyWith(
    stages: [
      ...state.stages,
      (id: _next(), name: name, milestone: false, tasks: const []),
    ],
  );

  void _tasks(int stage, List<GigTaskEdit> Function(List<GigTaskEdit>) edit) =>
      _stage(
        stage,
        (s) => (
          id: s.id,
          name: s.name,
          milestone: s.milestone,
          tasks: edit(s.tasks),
        ),
      );

  void addTask(int stage, String title) {
    if (title.trim().isEmpty) return;
    _tasks(stage, (t) => [...t, (id: _next(), title: title.trim(), days: 1)]);
  }

  void renameTask(int stage, int task, String title) => _tasks(
    stage,
    (t) => [
      for (final x in t)
        x.id == task ? (id: x.id, title: title, days: x.days) : x,
    ],
  );

  void taskDays(int stage, int task, int days) => _tasks(
    stage,
    (t) => [
      for (final x in t)
        x.id == task ? (id: x.id, title: x.title, days: days.clamp(1, 60)) : x,
    ],
  );

  void removeTask(int stage, int task) => _tasks(
    stage,
    (t) => [
      for (final x in t)
        if (x.id != task) x,
    ],
  );

  var _planIds = 0;
  String _planId(String prefix) =>
      '$prefix${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}'
      '${(_planIds++).toRadixString(36)}';

  /// The gig as the web creates it: each stage with tasks is a deliverable
  /// after the one before it, and marked stages are milestones; the end
  /// date dates the last milestone. [stageName] names an unnamed stage.
  GigPlan plan({
    required String Function(int n) stageName,
    String templateName = '',
  }) {
    final s = state;
    final owner = me;
    final stages = [
      for (final stage in s.stages)
        (
          stage: stage,
          tasks: [
            for (final t in stage.tasks)
              if (t.title.trim().isNotEmpty) t,
          ],
        ),
    ].where((e) => e.tasks.isNotEmpty).toList();
    final template = ProjectTemplate(
      key: s.template ?? 'blank',
      icon: '',
      roles: const ['Owner'],
      deliverables: [
        for (final (i, e) in stages.indexed)
          () {
            final name = e.stage.name.trim().isEmpty
                ? stageName(i + 1)
                : e.stage.name.trim();
            return TemplateDeliverable(
              key: 's$i',
              name: name,
              role: 'Owner',
              accept: name,
              after: i == 0 ? const [] : ['s${i - 1}'],
              milestone: e.stage.milestone ? name : null,
              tasks: [
                for (final t in e.tasks)
                  TemplateTask(t.title.trim(), t.days, t.days * 4),
              ],
            );
          }(),
      ],
    );
    final built = buildPlan(
      template,
      PlanInputs(
        owner: owner,
        accept: owner,
        start: s.start,
        outcome: s.outcome.trim().isEmpty ? s.name.trim() : s.outcome.trim(),
        due: s.end,
        activityName: templateName,
      ),
      newId: _planId,
    );
    return (
      project: NewProjectRequest(
        name: s.name.trim(),
        description: s.outcome.trim(),
        ownerId: owner,
        memberIds: [
          for (final id in s.people)
            if (id != owner) id,
        ],
        start: s.start,
        target: s.end,
        plan: built.plan,
        approvalPolicy: 'pm',
      ),
      milestones: [
        for (final m in built.milestones) (id: null, name: m.name, due: m.date),
      ],
    );
  }

  /// Creates a church programme as the web does: the project and its plan,
  /// approved by the programme lead. Programmes reloads to show it.
  /// Returns null when the form isn't ready.
  Future<ProjectItem?> createProgramme({
    required String Function(int n) stageName,
    String templateName = '',
  }) async {
    if (!state.ready) return null;
    state = state.copyWith(busy: true);
    try {
      final request = plan(
        stageName: stageName,
        templateName: templateName,
      ).project;
      final project = await guardSession(
        ref,
        () => ref.read(projectsRepositoryProvider).createWithPlan(request),
      );
      ref
        ..invalidate(projectsProvider)
        ..invalidate(taskOptionsProvider);
      return project;
    } finally {
      if (ref.mounted) state = state.copyWith(busy: false);
    }
  }

  /// Creates the gig and adds it to the Gigs list.
  Future<GigOutcome> create({
    required String Function(int n) stageName,
    String templateName = '',
  }) async {
    if (!state.ready) return GigOutcome.invalid;
    state = state.copyWith(busy: true);
    try {
      return await ref
          .read(gigsProvider(workspaceId).notifier)
          .create(plan(stageName: stageName, templateName: templateName));
    } finally {
      if (ref.mounted) state = state.copyWith(busy: false);
    }
  }
}
