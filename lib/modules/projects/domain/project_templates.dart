import '../../workspace/domain/workspace_kind.dart';

part 'templates/templates_business.dart';
part 'templates/templates_business_1.dart';
part 'templates/templates_business_2.dart';
part 'templates/templates_business_3.dart';
part 'templates/templates_family.dart';
part 'templates/templates_family_1.dart';
part 'templates/templates_family_2.dart';
part 'templates/templates_gigs.dart';
part 'templates/templates_gigs_1.dart';
part 'templates/templates_gigs_2.dart';
part 'templates/templates_gigs_3.dart';
part 'templates/templates_church.dart';
part 'templates/templates_church_1.dart';
part 'templates/templates_church_2.dart';

/// The plan's levels of detail, least first.
const planModes = ['Simple', 'Intermediate', 'Advanced'];

int modeLevel(String mode) => planModes.indexOf(mode).clamp(0, 2);

/// Every automation a plan can run, with the least mode that offers it.
const projectAutomations = [
  ('AUTO-01', 'Simple'),
  ('AUTO-02', 'Simple'),
  ('AUTO-03', 'Simple'),
  ('AUTO-04', 'Simple'),
  ('AUTO-05', 'Simple'),
  ('AUTO-06', 'Intermediate'),
  ('AUTO-07', 'Intermediate'),
  ('AUTO-08', 'Intermediate'),
  ('AUTO-09', 'Intermediate'),
  ('AUTO-10', 'Intermediate'),
  ('AUTO-11', 'Intermediate'),
  ('AUTO-12', 'Intermediate'),
  ('AUTO-13', 'Advanced'),
  ('AUTO-14', 'Advanced'),
  ('AUTO-15', 'Advanced'),
  ('AUTO-16', 'Advanced'),
  ('AUTO-17', 'Advanced'),
  ('AUTO-18', 'Advanced'),
];

/// Whether [code] can run in [mode].
bool automationAllowed(String code, String mode) =>
    modeLevel(
      projectAutomations.where((a) => a.$1 == code).firstOrNull?.$2 ?? 'Simple',
    ) <=
    modeLevel(mode);

class TemplateTask {
  const TemplateTask(this.title, this.duration, this.effort, {this.deps});
  final String title;

  /// Working days, and hours of effort.
  final int duration, effort;

  /// Earlier tasks in the same deliverable this waits for, by position.
  /// Null means the task before it.
  final List<int>? deps;

  TemplateTask copyWith({String? title, int? duration, int? effort}) =>
      TemplateTask(
        title ?? this.title,
        duration ?? this.duration,
        effort ?? this.effort,
        deps: deps,
      );
}

class TemplateDeliverable {
  const TemplateDeliverable({
    required this.key,
    required this.name,
    required this.role,
    required this.accept,
    required this.tasks,
    this.phase,
    this.after = const [],
    this.milestone,
    this.budget,
  });

  final String key, name, role, accept;
  final String? phase, milestone;

  /// Deliverables, by key, that must finish before this one starts.
  final List<String> after;
  final double? budget;
  final List<TemplateTask> tasks;

  int get days => tasks.fold(0, (sum, t) => sum + t.duration);

  TemplateDeliverable copyWith({
    String? key,
    String? name,
    String? role,
    String? accept,
    String? Function()? phase,
    String? Function()? milestone,
    List<String>? after,
    double? Function()? budget,
    List<TemplateTask>? tasks,
  }) => TemplateDeliverable(
    key: key ?? this.key,
    name: name ?? this.name,
    role: role ?? this.role,
    accept: accept ?? this.accept,
    phase: phase == null ? this.phase : phase(),
    milestone: milestone == null ? this.milestone : milestone(),
    after: after ?? this.after,
    budget: budget == null ? this.budget : budget(),
    tasks: tasks ?? this.tasks,
  );
}

class TemplateRisk {
  const TemplateRisk(this.title, this.next);
  final String title;

  /// What will be done about it.
  final String next;
}

/// A starting point for a new project: deliverables with tasks, the roles
/// that do them, expected risks and the automations it starts with.
class ProjectTemplate {
  const ProjectTemplate({
    required this.key,
    required this.icon,
    required this.roles,
    required this.deliverables,
    this.mode = 'Simple',
    this.budget,
    this.risks = const [],
    this.automations = const [],
  });

  final String key, mode;

  /// The web app's Lucide icon name; the screen maps it to an app icon.
  final String icon;
  final List<String> roles;
  final double? budget;
  final List<TemplateDeliverable> deliverables;
  final List<TemplateRisk> risks;
  final List<String> automations;

  bool get blank => key == 'blank';
  int get taskCount => deliverables.fold(0, (n, d) => n + d.tasks.length);
  int get days => deliverables.fold(0, (n, d) => n + d.days);

  ProjectTemplate copyWith({
    String? mode,
    List<String>? roles,
    List<TemplateDeliverable>? deliverables,
    List<TemplateRisk>? risks,
    List<String>? automations,
  }) => ProjectTemplate(
    key: key,
    icon: icon,
    mode: mode ?? this.mode,
    roles: roles ?? this.roles,
    budget: budget,
    deliverables: deliverables ?? this.deliverables,
    risks: risks ?? this.risks,
    automations: automations ?? this.automations,
  );

  /// This template at [next] mode, keeping only automations it allows.
  ProjectTemplate withMode(String next) => copyWith(
    mode: next,
    automations: [
      for (final a in automations)
        if (automationAllowed(a, next)) a,
    ],
  );
}

/// One empty deliverable with one empty task.
const blankTemplate = ProjectTemplate(
  key: 'blank',
  icon: 'FilePlus2',
  roles: ['Owner'],
  deliverables: [
    TemplateDeliverable(
      key: 'd1',
      name: '',
      role: 'Owner',
      milestone: 'Outcome delivered',
      accept: '',
      tasks: [TemplateTask('', 2, 8)],
    ),
  ],
  automations: ['AUTO-01', 'AUTO-02', 'AUTO-04'],
);

/// The built-in templates a workspace offers, as on the web.
List<ProjectTemplate> templatesFor(WorkspaceKind kind) => switch (kind) {
  WorkspaceKind.family => familyTemplates,
  WorkspaceKind.individual => gigTemplates,
  WorkspaceKind.church => churchTemplates,
  _ => businessTemplates,
};
