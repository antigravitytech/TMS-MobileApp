import '../domain/project.dart';
import '../domain/project_plan.dart';
import '../domain/project_reviews.dart';
import 'mock_project_controls.dart';
import 'project_detail_repository.dart';
import 'projects_repository.dart';

/// Plans built around the preview's projects, dated around today and kept
/// for the session. Makes no network requests.
class MockProjectDetailRepository implements ProjectDetailRepository {
  MockProjectDetailRepository(
    this._projects, {
    required this.me,
    Map<String, ProjectDetail>? store,
    this.extra,
  }) : _saved = store ?? {};

  final ProjectsRepository _projects;
  final String me;

  /// Finds a project the preview list doesn't hold, such as a gig.
  final ProjectItem? Function(String id)? extra;

  /// Saved plans by project id.
  final Map<String, ProjectDetail> _saved;

  @override
  Future<ProjectDetail> load(String projectId) async {
    if (_saved[projectId] case final saved?) return saved;
    final project =
        (await _projects.list()).where((p) => p.id == projectId).firstOrNull ??
        extra?.call(projectId) ??
        (throw StateError('No project $projectId'));
    return _saved[projectId] = _seed(project);
  }

  @override
  Future<List<ProjectReview>> reviews() async => newestReviews([
    for (final project in await _projects.list())
      ...reviewsWaiting(await load(project.id), draft: project.draft),
  ]);

  @override
  Future<ProjectDetail> save(
    ProjectDetail previous,
    ProjectDetail next,
  ) async => _saved[next.id] = next.copyWith(version: previous.version + 1);

  @override
  Future<ProjectDetail> act(
    ProjectDetail current,
    Deliverable d,
    DeliverableAction action, {
    String text = '',
  }) => save(current, action.apply(current, d, text, DateTime.now()));

  ProjectDetail _seed(ProjectItem project) {
    final base = _simple(project);
    final seeded = seededControls(project, me);
    if (seeded == null) return base;
    return ProjectDetail(
      id: base.id,
      name: base.name,
      health: base.health,
      me: me,
      people: base.people,
      mode: project.mode ?? 'Simple',
      outcome: project.id == 'mock-pos'
          ? 'All three branches take card payments in under 3 minutes per customer'
          : base.outcome,
      brief: base.brief,
      acceptOwner: base.acceptOwner,
      start: base.start,
      canManage: base.canManage,
      deliverables: seeded.deliverables,
      tasks: seeded.tasks,
      milestones: seeded.milestones,
      controls: seeded.controls,
      activity: base.activity,
    );
  }

  ProjectDetail _simple(ProjectItem project) {
    final now = DateTime.now();
    DateTime at(int days) => DateTime(now.year, now.month, now.day + days);
    final owner = project.owner;
    const team = ['Sarah Johnson', 'Tunde Bakare', 'Amaka Eze', 'David Mensah'];
    final portal = project.id == 'mock-portal';
    final names = portal
        ? ['Discovery', 'Checkout v2', 'Payments', 'Launch']
        : ['Scope agreed', 'First release', 'Handover'];
    final deliverables = [
      for (final (i, name) in names.indexed)
        Deliverable(
          id: 'd$i',
          name: name,
          owner: owner,
          reviewer: owner,
          accept: i == 0 ? 'Signed off by the sponsor' : '',
          state: switch (i) {
            0 =>
              portal ? DeliverableState.notRecorded : DeliverableState.accepted,
            1 || 2 when portal => DeliverableState.submitted,
            1 => DeliverableState.inProgress,
            _ => DeliverableState.notStarted,
          },
          acceptedVersion: i == 0 && !portal ? 1 : null,
          acceptedBy: i == 0 && !portal ? owner : null,
          due: at(portal ? [-27, 5, 12, 20][i] : [-10, 6, 18][i]),
        ),
    ];
    final tasks = portal
        ? [
            ('Portal information architecture map', 0, 0, -26, 1),
            ('Password reset emails', 0, 1, -8, 1),
            ('Design tokens audit', 0, 2, -10, 1),
            ('Session timeout handling', 0, 1, -6, 3),
            ('Accessibility pass on forms', 1, 2, -2, 3),
            ('Error states for portal forms', 1, 2, 0, 2),
            ('Onboarding flow usability test', 1, 0, 1, 2),
            ('Regression test plan for portal', 1, 3, -1, 2),
            ('Checkout screens to approved mockup', 1, 2, -1, 3),
            ('Refactor auth middleware', 2, 1, -3, 1),
            ('Payment webhook retry handler', 2, 1, 1, 2),
          ]
        : [
            ('Agree the scope', 0, 0, -14, 3),
            ('Build the first version', 1, 1, -2, 6),
            ('Test with users', 1, 2, 3, 3),
            ('Write the handover notes', 2, 3, 12, 2),
          ];
    return ProjectDetail(
      id: project.id,
      name: project.name,
      health: project.health,
      me: me,
      people: {
        for (final n in [me, owner, ...team]) n: n,
      },
      mode: project.mode ?? 'Simple',
      outcome: project.name,
      brief: 'Deliver ${project.name} on the promised dates.',
      acceptOwner: owner,
      start: at(-30),
      migrated: portal,
      canManage: owner == me,
      deliverables: deliverables,
      tasks: [
        for (final (i, (title, d, person, start, days)) in tasks.indexed)
          PlanTask(
            id: 'mock-${project.id}-t$i',
            title: title,
            deliverable: 'd$d',
            owner: team[person],
            start: at(start),
            duration: days,
            state: d == 0
                ? PlanTaskState.done
                : start < 0
                ? PlanTaskState.doing
                : PlanTaskState.todo,
          ),
      ],
      milestones: [
        for (final d in deliverables)
          PlanMilestone(
            id: 'm-${d.id}',
            name: d.name,
            date: d.due,
            deliverables: [d.id],
          ),
      ],
      activity: [
        if (portal)
          (
            at: at(0),
            who: 'System',
            text:
                'Migrated to the new project engine: done work kept, acceptance '
                'marked “not recorded”, no baseline invented',
          )
        else
          (at: at(-30), who: owner, text: 'Project created'),
      ],
    );
  }
}
