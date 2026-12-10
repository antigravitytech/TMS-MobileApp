import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../projects/domain/project_templates.dart';
import '../domain/family_plan.dart';
import 'family_plan_controller.dart';

/// Simple, Intermediate or Advanced, as on the web.
enum FamilyPlanLevel { simple, intermediate, advanced }

/// One step in the New family plan form.
class PlanStepEdit {
  const PlanStepEdit({
    required this.id,
    required this.title,
    required this.stage,
    this.on = true,
    this.owner,
    this.days = 1,
  });

  final int id;
  final String title, stage;
  final bool on;

  /// A member id, or null when nobody has been picked.
  final String? owner;

  /// How long the step takes, from 1 to 60 days.
  final int days;

  PlanStepEdit copyWith({
    String? title,
    String? stage,
    bool? on,
    String? Function()? owner,
    int? days,
  }) => PlanStepEdit(
    id: id,
    title: title ?? this.title,
    stage: stage ?? this.stage,
    on: on ?? this.on,
    owner: owner == null ? this.owner : owner(),
    days: days ?? this.days,
  );
}

class NewFamilyPlanState {
  const NewFamilyPlanState({
    this.level = FamilyPlanLevel.simple,
    this.template,
    this.name = '',
    this.date,
    this.members,
    this.steps = const [],
    this.budget = '',
    this.nextId = 0,
  });

  final FamilyPlanLevel level;

  /// The family template's key, or null for a blank plan.
  final String? template;
  final String name, budget;
  final DateTime? date;

  /// Who's in, or null until someone is tapped, which means the defaults.
  final Set<String>? members;
  final List<PlanStepEdit> steps;
  final int nextId;

  /// Stage names in order, as the steps first use them.
  List<String> get stages => {for (final s in steps) s.stage}.toList();
  List<PlanStepEdit> get kept => [
    for (final s in steps)
      if (s.on) s,
  ];
  bool get ready => name.trim().length >= 2 && kept.isNotEmpty;

  NewFamilyPlanState copyWith({
    FamilyPlanLevel? level,
    String? Function()? template,
    String? name,
    DateTime? Function()? date,
    Set<String>? members,
    List<PlanStepEdit>? steps,
    String? budget,
    int? nextId,
  }) => NewFamilyPlanState(
    level: level ?? this.level,
    template: template == null ? this.template : template(),
    name: name ?? this.name,
    date: date == null ? this.date : date(),
    members: members ?? this.members,
    steps: steps ?? this.steps,
    budget: budget ?? this.budget,
    nextId: nextId ?? this.nextId,
  );
}

/// A template's wording, translated by the screen: its name, each stage's
/// name and each step's title, in template order.
typedef FamilyTemplateText = ({
  String name,
  List<String> stages,
  List<String> steps,
});

final newFamilyPlanProvider = NotifierProvider.autoDispose
    .family<NewFamilyPlan, NewFamilyPlanState, String>(NewFamilyPlan.new);

/// The New family plan form for one workspace.
class NewFamilyPlan extends Notifier<NewFamilyPlanState> {
  NewFamilyPlan(this.workspaceId);
  final String workspaceId;

  @override
  NewFamilyPlanState build() => const NewFamilyPlanState();

  void level(FamilyPlanLevel level) => state = state.copyWith(level: level);
  void name(String name) => state = state.copyWith(name: name);
  void date(DateTime? date) => state = state.copyWith(date: () => date);
  void budget(String budget) => state = state.copyWith(budget: budget);

  /// Starts again from template [key], or blank when null. A blank plan has
  /// no steps and no name; a template brings its name, stages and steps.
  void pick(String? key, FamilyTemplateText? text) {
    final template = key == null
        ? null
        : familyTemplates.where((t) => t.key == key).firstOrNull;
    final steps = <PlanStepEdit>[];
    if (template != null && text != null) {
      for (final (d, deliverable) in template.deliverables.indexed) {
        for (final task in deliverable.tasks) {
          steps.add(
            PlanStepEdit(
              id: steps.length,
              title: steps.length < text.steps.length
                  ? text.steps[steps.length]
                  : task.title,
              stage: d < text.stages.length ? text.stages[d] : deliverable.name,
              days: task.duration.clamp(1, 60),
            ),
          );
        }
      }
    }
    state = state.copyWith(
      template: () => template?.key,
      name: template == null ? '' : text?.name ?? '',
      steps: steps,
      nextId: steps.length,
    );
  }

  /// The people picked: my picks, or by default everyone in live mode (a
  /// live plan needs a reviewer) and the preview's parent otherwise.
  Set<String> members(List<PlanMember> people, {required bool live}) {
    final ids = people.map((p) => p.id).toSet();
    final picked = state.members;
    if (picked != null) return picked.intersection(ids);
    return live ? ids : ids.intersection(const {'Ibrahim'});
  }

  void toggleMember(String id, List<PlanMember> people, {required bool live}) {
    final current = {...members(people, live: live)};
    if (!current.remove(id)) current.add(id);
    state = state.copyWith(members: current);
  }

  void _step(int id, PlanStepEdit Function(PlanStepEdit) change) =>
      state = state.copyWith(
        steps: [for (final s in state.steps) s.id == id ? change(s) : s],
      );

  void toggleStep(int id) => _step(id, (s) => s.copyWith(on: !s.on));
  void stepDays(int id, int days) =>
      _step(id, (s) => s.copyWith(days: days.clamp(1, 60)));
  void stepOwner(int id, String? owner) =>
      _step(id, (s) => s.copyWith(owner: () => owner));
  void removeStep(int id) => state = state.copyWith(
    steps: [
      for (final s in state.steps)
        if (s.id != id) s,
    ],
  );

  /// Adds [title] to [stage]; blank titles are ignored.
  void addStep(String title, String stage) {
    if (title.trim().isEmpty) return;
    state = state.copyWith(
      steps: [
        ...state.steps,
        PlanStepEdit(id: state.nextId, title: title.trim(), stage: stage),
      ],
      nextId: state.nextId + 1,
    );
  }

  void renameStage(String from, String to) => state = state.copyWith(
    steps: [
      for (final s in state.steps) s.stage == from ? s.copyWith(stage: to) : s,
    ],
  );

  /// The plan to create from the form, with the people in [people].
  PlanDraft draft(List<PlanMember> people, {required bool live}) {
    final picked = members(people, live: live);
    final staged = state.level != FamilyPlanLevel.simple;
    final budget = int.tryParse(state.budget.trim());
    return (
      title: state.name.trim(),
      mode: state.level.index,
      steps: [
        for (final s in state.kept)
          (
            title: s.title,
            stage: staged ? s.stage : null,
            owner: staged ? s.owner : null,
            days: staged ? s.days : 1,
          ),
      ],
      members: [
        for (final p in people)
          if (picked.contains(p.id)) p,
      ],
      date: state.date,
      budget: staged && budget != null && budget > 0 ? budget : null,
    );
  }

  /// Creates the plan; returns the failure, or null once it's saved.
  Future<Object?> create({required bool live}) {
    final plans = ref.read(familyPlanControllerProvider(workspaceId));
    return plans.create(draft(plans.people, live: live));
  }
}
