part of '../project_templates.dart';

class TemplateTask {
  const TemplateTask(
    this.title,
    this.duration,
    this.effort, {
    this.deps,
    this.owner,
    this.uid = '',
  });

  factory TemplateTask.fromJson(Json k) => TemplateTask(
    jsonText(k['title']),
    switch (jsonNumber(k['duration'])?.toInt()) {
      final n? when n > 0 => n,
      _ => 1,
    },
    jsonNumber(k['effort'])?.toInt() ?? 0,
    deps: switch (k['deps']) {
      final List<dynamic> list => [
        for (final d in list)
          if (d is num) d.toInt(),
      ],
      _ => null,
    },
    owner: jsonMaybe(k['owner']),
    uid: jsonText(k['uid']),
  );

  final String title;

  /// Working days, and hours of effort.
  final int duration, effort;

  /// Earlier tasks in the same deliverable this waits for, by position.
  /// Null means the task before it.
  final List<int>? deps;

  /// Who does it on the project being set up; never saved in a template.
  final String? owner;

  /// Names the task while it is being edited, so reordering can follow it.
  final String uid;

  TemplateTask copyWith({
    String? title,
    int? duration,
    int? effort,
    List<int>? Function()? deps,
    String? Function()? owner,
    String? uid,
  }) => TemplateTask(
    title ?? this.title,
    duration ?? this.duration,
    effort ?? this.effort,
    deps: deps == null ? this.deps : deps(),
    owner: owner == null ? this.owner : owner(),
    uid: uid ?? this.uid,
  );

  Json toJson() => {
    'title': title,
    'duration': duration,
    'effort': effort,
    'deps': deps,
    'owner': ?owner,
    if (uid.isNotEmpty) 'uid': uid,
  };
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
    this.owner,
  });

  factory TemplateDeliverable.fromJson(Json d, int index) =>
      TemplateDeliverable(
        key: jsonText(d['key']).isEmpty ? 'd${index + 1}' : jsonText(d['key']),
        name: jsonText(d['name']),
        role: jsonText(d['role']),
        accept: jsonText(d['accept']),
        phase: jsonMaybe(d['phase']),
        after: jsonTexts(d['after']),
        // An empty milestone is one still being named.
        milestone: d['milestone'] is String ? d['milestone'] as String : null,
        budget: jsonNumber(d['budget'])?.toDouble(),
        owner: jsonMaybe(d['owner']),
        tasks: [for (final k in jsonRows(d['tasks'])) TemplateTask.fromJson(k)],
      );

  final String key, name, role, accept;
  final String? phase, milestone;

  /// Deliverables, by key, that must finish before this one starts.
  final List<String> after;
  final double? budget;
  final List<TemplateTask> tasks;

  /// Who is responsible on the project being set up; never saved in a
  /// template.
  final String? owner;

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
    String? Function()? owner,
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
    owner: owner == null ? this.owner : owner(),
    tasks: tasks ?? this.tasks,
  );

  Json toJson() => {
    'key': key,
    'name': name,
    'phase': phase,
    'role': role,
    'after': after,
    'milestone': milestone,
    'accept': accept,
    'budget': budget,
    'owner': ?owner,
    'tasks': [for (final t in tasks) t.toJson()],
  };
}

class TemplateRisk {
  const TemplateRisk(this.title, this.next);
  final String title;

  /// What will be done about it.
  final String next;
}
