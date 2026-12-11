import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sabi_pipu_tms/modules/individual/application/new_gig.dart';
import 'package:sabi_pipu_tms/modules/projects/data/projects_repository.dart';
import 'package:sabi_pipu_tms/modules/projects/domain/project.dart';

const _brand = (name: 'Logo & brand identity', purpose: 'A brand pack');
const _harvest = (
  name: 'Harvest thanksgiving',
  purpose: 'Plan the service, bazaar and the account afterwards.',
);

/// Records the programme New programme creates.
class _Projects implements ProjectsRepository {
  NewProjectRequest? created;

  @override
  Future<ProjectItem> createWithPlan(NewProjectRequest request) async {
    created = request;
    return ProjectItem(
      id: 'p-1',
      name: request.name,
      health: ProjectHealth.onTrack,
      owner: request.ownerId,
      progress: 0,
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

String _stage(int n) => 'Stage $n';

void main() {
  late ProviderContainer c;
  NewGigController form() => c.read(newGigProvider('ws').notifier);
  NewGigState state() => c.read(newGigProvider('ws'));

  setUp(() {
    c = ProviderContainer.test();
    c.listen(newGigProvider('ws'), (_, _) {});
  });

  test('a template fills the stages, milestones and tasks', () {
    form().pick('brand', _brand, 'Stage 1');
    final s = state();
    expect(
      (s.template, s.name, s.outcome),
      ('brand', 'Logo & brand identity', 'A brand pack'),
    );
    expect(s.stages.map((x) => x.name), [
      'Brief agreed',
      'Concepts shared',
      'Final files delivered',
    ]);
    expect(s.stages.map((x) => x.milestone), [false, true, true]);
    expect(s.taskCount, 7);
    // Like the web, the end is two weeks after today's start.
    expect(s.end.difference(s.start).inDays, 14);
    expect(s.ready, isTrue);
  });

  test('blank starts with one empty milestone stage', () {
    form().pick(null, null, 'Stage 1');
    var s = state();
    expect(s.stages.single.name, 'Stage 1');
    expect(s.stages.single.milestone, isTrue);
    expect(s.ready, isFalse);
    form()
      ..setName('Website')
      ..addTask(s.stages.single.id, '  Homepage ')
      ..addTask(s.stages.single.id, '   ');
    s = state();
    expect(s.stages.single.tasks.map((t) => (t.title, t.days)), [
      ('Homepage', 1),
    ]);
    expect(s.ready, isTrue);
    form().setEnd(s.start.subtract(const Duration(days: 1)));
    expect((state().badDates, state().ready), (true, false));
  });

  test('tasks keep 1 to 60 days and the last stage stays', () {
    form().pick(null, null, 'Stage 1');
    final stage = state().stages.single.id;
    form().addTask(stage, 'Design');
    final task = state().stages.single.tasks.single.id;
    form().taskDays(stage, task, 0);
    expect(state().stages.single.tasks.single.days, 1);
    form().taskDays(stage, task, 99);
    expect(state().stages.single.tasks.single.days, 60);
    form().removeStage(stage);
    expect(state().stages, hasLength(1));
    form().addStage('Stage 2');
    form().removeStage(stage);
    expect(state().stages.single.name, 'Stage 2');
  });

  test('the plan follows the stages, as the web builds it', () {
    form().pick('brand', _brand, 'Stage 1');
    final first = state().stages.first.id;
    form()
      ..renameStage(first, '  ')
      ..setPeople({form().me, 'u2'});
    final plan = form().plan(stageName: _stage);
    final project = plan.project;
    expect(project.approvalPolicy, 'pm');
    expect(project.memberIds, ['u2']);
    expect(project.target, state().end);
    final deliverables = (project.plan['deliverables'] as List).cast<Map>();
    // An unnamed stage takes its number.
    expect(deliverables.map((d) => d['name']), [
      'Stage 1',
      'Concepts shared',
      'Final files delivered',
    ]);
    expect(project.plan['tasks'], hasLength(7));
    expect(plan.milestones.map((m) => m.name), [
      'Concepts shared',
      'Final files delivered',
    ]);
    // The end date dates the last milestone.
    expect(plan.milestones.last.due, state().end);
  });

  test('a church template fills the programme, as on the web', () {
    form().pick('harvest', _harvest, 'Stage 1');
    final s = state();
    expect(s.name, 'Harvest thanksgiving');
    expect(s.stages.map((x) => x.name), [
      'Plan agreed',
      'Church ready',
      'Thanksgiving day',
      'Money counted and shared',
    ]);
    expect(s.stages.map((x) => x.milestone), [false, false, true, true]);
    // The web shows "9 tasks · 4 stages".
    expect(s.taskCount, 9);
  });

  test('New programme creates the project and its plan', () async {
    final projects = _Projects();
    c = ProviderContainer.test(
      overrides: [projectsRepositoryProvider.overrideWithValue(projects)],
    );
    c.listen(newGigProvider('ws'), (_, _) {});
    expect(await form().createProgramme(stageName: _stage), isNull);
    expect(projects.created, isNull);

    form().pick('harvest', _harvest, 'Stage 1');
    final project = await form().createProgramme(
      stageName: _stage,
      templateName: 'Harvest thanksgiving',
    );
    expect(project?.id, 'p-1');
    final request = projects.created!;
    expect(request.name, 'Harvest thanksgiving');
    expect(request.approvalPolicy, 'pm');
    expect(request.target, state().end);
    expect(request.plan['tasks'], hasLength(9));
    expect(state().busy, isFalse);
  });
}
