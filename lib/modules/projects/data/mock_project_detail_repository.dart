import '../domain/plan_editor.dart';
import '../domain/project.dart';
import '../domain/project_automations.dart' as rules;
import '../domain/project_capacity.dart';
import '../domain/project_detail.dart';
import '../domain/project_plan.dart';
import '../domain/project_reviews.dart';
import '../domain/work_calendar.dart';
import 'mock_project_seeds.dart';
import 'project_detail_repository.dart';
import 'projects_repository.dart';

/// Plans built around the preview's projects and kept for the session. It
/// applies what the server would. Makes no network requests.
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
    return _saved[projectId] ??= seedProject(project, me);
  }

  Future<List<ProjectDetail>> _all() async => [
    for (final project in await _projects.list()) await load(project.id),
  ];

  @override
  Future<List<ProjectReview>> reviews() async => newestReviews([
    for (final p in await _all())
      ...reviewsWaiting(
        p.plan,
        project: p.name,
        me: me,
        managers: p.managers,
        nameOf: p.nameOf,
      ),
  ]);

  @override
  Future<List<NamedPlan>> plans() async => [
    for (final p in await _all()) (plan: p.plan, name: p.name),
  ];

  @override
  Future<List<Leave>> leave() async => [
    (
      person: 'Sarah Johnson',
      from: addDays(mondayOf(today()), 9),
      to: addDays(mondayOf(today()), 11),
      reason: 'Annual leave',
    ),
  ];

  ProjectDetail _keep(ProjectDetail current, ProjectPlan next) =>
      _saved[current.id] = current.withPlan(
        next.clone()..version = current.plan.version + 1,
      );

  @override
  Future<ProjectDetail> savePlan(
    ProjectDetail current,
    ProjectPlan next, {
    List<String> fileIds = const [],
  }) async => _keep(current, next);

  @override
  Future<ProjectDetail> saveTask(
    ProjectDetail current,
    PlanTask task, {
    String? log,
  }) async {
    final next = current.plan.clone();
    next.tasks = [for (final t in next.tasks) t.id == task.id ? task : t];
    if (log != null) next.log(me, log);
    return _keep(current, next);
  }

  @override
  Future<ProjectDetail> act(
    ProjectDetail current,
    String deliverable,
    DeliverableAction action, {
    String? reason,
    String? name,
    ProjectFile? file,
  }) async {
    final next = current.plan.clone();
    final edit = current.editor(next);
    switch (action) {
      case DeliverableAction.submit:
        edit.submit(deliverable);
      case DeliverableAction.accept:
        edit.accept(deliverable);
      case DeliverableAction.giveBack:
        edit.giveBack(deliverable, reason ?? '');
      case DeliverableAction.evidence:
        final label = name ?? file?.name ?? '';
        edit.addEvidence(deliverable, label, fileId: file?.id, url: file?.url);
        next.files.add(
          PlanFile({
            'id': newPlanId('f'),
            'name': label,
            'file_id': ?file?.id,
            'url': ?file?.url,
            'deliverable': deliverable,
            'version': 1,
            'by': me,
            'at': isoDay(today()),
          }),
        );
    }
    return _keep(current, next);
  }

  @override
  Future<ProjectFile> upload(
    String projectId,
    String path,
    String name,
  ) async => (id: newPlanId('file'), url: path, name: name);

  @override
  Future<ProjectDetail> runAutomations(
    ProjectDetail current, {
    String? rule,
  }) async {
    final next = current.plan.clone();
    rules.runAutomations(
      next,
      managers: current.managers,
      only: rule,
      say: (e) =>
          '${e.facts['name'] ?? 'Done'} · ${e.to.map(current.nameOf).join(', ')}',
    );
    return _keep(current, next);
  }

  @override
  Future<ProjectDetail> updateProject(
    ProjectDetail current,
    ProjectChange change,
  ) async => _saved[current.id] = current.withInfo(
    current.info.copyWith(
      name: change.name,
      description: change.description,
      start: change.start,
      target: change.target,
      confidential: change.confidential,
      color: change.color,
      ownerId: change.ownerId,
      alternateId: change.alternateId == null ? null : () => change.alternateId,
    ),
  );
}
