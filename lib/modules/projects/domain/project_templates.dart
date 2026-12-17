import '../../workspace/domain/workspace_kind.dart';
import 'plan_json.dart';
import 'project_automations.dart';
import 'project_plan.dart';

export 'project_plan.dart' show modeLevel, planModes;

part 'templates/template_items.dart';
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

/// A starting point for a new project: deliverables with tasks, the roles
/// that do them, expected risks and the automations it starts with. The
/// app's own are named in the translation catalog; a workspace's own
/// ([custom]) carry their [name] and [purpose].
class ProjectTemplate {
  const ProjectTemplate({
    required this.key,
    required this.icon,
    required this.roles,
    required this.deliverables,
    this.id = '',
    this.name = '',
    this.purpose = '',
    this.custom = false,
    this.createdBy,
    this.mode = 'Simple',
    this.budget,
    this.risks = const [],
    this.automations = const [],
  });

  /// Reads a template that may miss any of its lists or fields.
  factory ProjectTemplate.fromJson(Json r) {
    final roles = jsonTexts(r['roles']);
    final autos = r['automations'];
    return ProjectTemplate(
      id: jsonText(r['id']),
      key: jsonText(r['key'], jsonText(r['id'])),
      name: jsonText(r['name']),
      purpose: jsonText(r['purpose']),
      mode: planModes.contains(r['mode']) ? r['mode'] as String : 'Simple',
      icon: jsonText(r['icon']),
      roles: roles.isEmpty ? const ['Owner'] : roles,
      budget: jsonNumber(r['budget'])?.toDouble(),
      deliverables: [
        for (final (i, d) in jsonRows(r['deliverables']).indexed)
          TemplateDeliverable.fromJson(d, i),
      ],
      risks: [
        for (final k in jsonRows(r['risks']))
          TemplateRisk(jsonText(k['title']), jsonText(k['next'])),
      ],
      automations: autos is Map
          ? [
              for (final MapEntry(:key, :value) in autos.entries)
                if (value == true) '$key',
            ]
          : jsonTexts(autos),
      custom: r['custom'] != false,
      createdBy: jsonMaybe(r['created_by']),
    );
  }

  final String id, key, mode, name, purpose;

  /// Made in this workspace, so it can be updated and deleted.
  final bool custom;
  final String? createdBy;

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
    String? id,
    String? key,
    String? name,
    String? purpose,
    bool? custom,
    String? mode,
    List<String>? roles,
    double? Function()? budget,
    List<TemplateDeliverable>? deliverables,
    List<TemplateRisk>? risks,
    List<String>? automations,
  }) => ProjectTemplate(
    id: id ?? this.id,
    key: key ?? this.key,
    name: name ?? this.name,
    purpose: purpose ?? this.purpose,
    custom: custom ?? this.custom,
    createdBy: createdBy,
    icon: icon,
    mode: mode ?? this.mode,
    roles: roles ?? this.roles,
    budget: budget == null ? this.budget : budget(),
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

  Json toJson() => {
    'id': id,
    'key': key,
    'name': name,
    'purpose': purpose,
    'mode': mode,
    'icon': icon,
    'roles': roles,
    'budget': budget,
    'deliverables': [for (final d in deliverables) d.toJson()],
    'risks': [
      for (final r in risks) {'title': r.title, 'next': r.next},
    ],
    'automations': automations,
    'custom': custom,
    'created_by': createdBy,
  };
}

/// One empty deliverable with one empty task.
const blankTemplate = ProjectTemplate(
  id: 'blank',
  key: 'blank',
  custom: true,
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
  automations: ['AUTO-01', 'AUTO-06', 'AUTO-02', 'AUTO-03', 'AUTO-04'],
);

/// Every built-in also tells the person who can help when a task is
/// blocked, and the next person when the work they wait for is done.
List<ProjectTemplate> _ready(List<ProjectTemplate> templates) => [
  for (final t in templates)
    t.copyWith(
      id: 'builtin-${t.key}',
      automations: {...t.automations, 'AUTO-03', 'AUTO-06'}.toList(),
    ),
];

/// The built-in templates a workspace offers, as on the web.
List<ProjectTemplate> templatesFor(WorkspaceKind kind) => switch (kind) {
  WorkspaceKind.family => familyTemplates,
  WorkspaceKind.individual => gigTemplates,
  WorkspaceKind.church => churchTemplates,
  _ => businessTemplates,
};

ProjectTemplate? builtInTemplate(String? key) => [
  ...businessTemplates,
  ...familyTemplates,
  ...gigTemplates,
  ...churchTemplates,
].where((t) => t.key == key).firstOrNull;
