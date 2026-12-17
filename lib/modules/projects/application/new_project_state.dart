import 'dart:convert';

import '../domain/project.dart';
import '../domain/project_draft.dart';
import '../domain/project_templates.dart';
import '../domain/work_plan.dart';

/// Where the draft is kept so far.
enum DraftSaved { none, saving, device, server, failed }

/// Why the wizard can't move on yet.
enum NewProjectIssue { nameTooShort, badDates, pickTemplate, fixPlan }

/// What was made, for the last screen.
typedef LaunchedProject = ({
  ProjectItem project,
  int deliverables,
  int tasks,
  int people,
  int invites,
});

class NewProjectState {
  const NewProjectState(
    this.draft, {
    required this.me,
    this.saved = DraftSaved.none,
    this.busy = false,
    this.launched,
  });

  final ProjectDraft draft;
  final String me;
  final DraftSaved saved;
  final bool busy;
  final LaunchedProject? launched;

  ProjectStep get step => ProjectStep.values[draft.step];
  bool get badDates => draft.due?.isBefore(draft.start) ?? false;
  List<TemplateIssue> get issues =>
      draft.plan == null ? const [] : templateIssues(draft.plan!);

  /// Everyone who manages it, the owner first.
  List<String> get managers => [
    draft.owner,
    for (final id in draft.managers)
      if (id != draft.owner) id,
  ];

  /// The confirmers picked who are still on the team and can be asked.
  List<String> get chosen => [
    for (final id in draft.confirmers)
      if (draft.workers.contains(id)) id,
  ];
  List<String> get confirmers => chosen.isEmpty ? [draft.owner] : chosen;

  /// Whether each step has what it needs.
  bool ready(ProjectStep step) => switch (step) {
    ProjectStep.basics => draft.name.trim().length >= 2 && !badDates,
    ProjectStep.work => draft.plan != null && issues.isEmpty,
    _ => true,
  };

  /// The first step with something missing; later ones can't be opened yet.
  ProjectStep? get unfinished =>
      ProjectStep.values.where((s) => !ready(s)).firstOrNull;
  bool canOpen(ProjectStep to) =>
      unfinished == null || to.index <= unfinished!.index;

  /// What's left to make the set-up complete, as the ring counts it.
  Map<String, bool> get checks => {
    'name': ready(ProjectStep.basics),
    'outcome': draft.outcome.trim().isNotEmpty,
    'people': draft.team.length + draft.invites.length > 1 || draft.step > 2,
    'confirm': chosen.isNotEmpty,
    'work': ready(ProjectStep.work),
  };
  int get score =>
      (checks.values.where((ok) => ok).length / checks.length * 100).round();

  /// The work was changed since the template was picked.
  bool get modified {
    final base = draft.base, plan = draft.plan;
    if (base == null || plan == null || base.blank) return false;
    String work(ProjectTemplate t) {
      final row = t.asTemplate().toJson();
      return jsonEncode([
        for (final key in ['budget', 'deliverables', 'risks', 'automations'])
          row[key],
      ]);
    }

    return work(plan) != work(base);
  }

  NewProjectState copyWith({
    ProjectDraft? draft,
    DraftSaved? saved,
    bool? busy,
    LaunchedProject? launched,
  }) => NewProjectState(
    draft ?? this.draft,
    me: me,
    saved: saved ?? this.saved,
    busy: busy ?? this.busy,
    launched: launched ?? this.launched,
  );
}
