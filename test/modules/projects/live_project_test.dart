import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sabi_pipu_tms/core/network/api_response.dart';
import 'package:sabi_pipu_tms/modules/projects/application/project_detail_controller.dart';
import 'package:sabi_pipu_tms/modules/projects/domain/plan_editor.dart';
import 'package:sabi_pipu_tms/modules/projects/domain/project_detail.dart';
import 'package:sabi_pipu_tms/modules/projects/domain/project_plan.dart';

import 'project_fixtures.dart';

const _savePlan = 'PUT /project/update-plan/p1/';
const _read = 'GET /project/get-plan/p1/';

void main() {
  late FakeNetwork network;
  late ProviderContainer c;

  Future<ProjectDetail> open({
    Map<String, dynamic>? project,
    Map<String, dynamic>? plan,
  }) async {
    network = projectNetwork(project: project, plan: plan);
    c = liveContainer(network);
    final sub = c.listen(projectDetailProvider('p1'), (_, _) {});
    addTearDown(sub.close);
    return c.read(projectDetailProvider('p1').future);
  }

  ProjectDetailController page() =>
      c.read(projectDetailProvider('p1').notifier);
  ProjectDetail shown() => c.read(projectDetailProvider('p1')).requireValue;

  final twoTasks = planJson({
    'deliverables': [
      deliverableJson('d', {'owner': 'ada', 'state': 'submitted'}),
    ],
    'tasks': [
      taskJson('a', {'owner': 'ada'}),
      taskJson('b', {'owner': 'me'}),
    ],
  });
  final asMember = projectJson({
    'owner': person('boss', 'Bola'),
    'my_role': 'member',
    'permissions': {for (final k in everything.keys) k: false},
  });

  test('a project reads its people and what I may do', () async {
    final p = await open(plan: twoTasks);
    expect(p.nameOf('ada'), 'Ada Obi');
    expect(p.canManage, isTrue);
    expect(p.managers, ['me']);
    expect(p.mayReview(p.plan.deliverable('d')!), isTrue);
  });

  test(
    'an edit sends the version it was made on and shows the result',
    () async {
      await open(plan: twoTasks);
      await page().edit((e) => e.renameTask('a', 'Mockups'));
      final body = network.bodies(_savePlan).single;
      expect(body['base_version'], 3);
      final tasks = (body['plan'] as Map)['tasks'] as List;
      expect(tasks.first['title'], 'Mockups');
      expect(shown().plan.version, 4);
      expect(shown().plan.task('a')!.title, 'Mockups');
    },
  );

  test('edits made together are saved one after another', () async {
    await open(plan: twoTasks);
    await Future.wait([
      page().edit((e) => e.renameTask('a', 'One')),
      page().edit((e) => e.renameTask('b', 'Two')),
      page().edit((e) => e.setDuration('b', 4)),
    ]);
    expect(
      [for (final b in network.bodies(_savePlan)) b['base_version']],
      [3, 4, 5],
    );
    expect(shown().plan.task('a')!.title, 'One');
    expect(shown().plan.task('b')!.title, 'Two');
    expect(shown().plan.task('b')!.duration, 4);
  });

  test('AC-12 when someone else saved first the plan reloads', () async {
    await open(plan: twoTasks);
    network.answers[_savePlan] = (_) => Refused.stale;
    network.answers[_read] = (_) => {
      ...twoTasks,
      'version': 9,
      'outcome': 'Theirs',
    };
    await expectLater(
      page().edit((e) => e.renameTask('a', 'Mine')),
      failsWith(NetworkFailureType.conflict),
    );
    expect(shown().plan.outcome, 'Theirs');
    expect(shown().plan.task('a')!.title, 'a');
    // The page still works afterwards.
    network.answers[_savePlan] = (s) => {
      ...(s.data! as Map<String, dynamic>)['plan'] as Map<String, dynamic>,
      'version': 10,
    };
    await page().edit((e) => e.renameTask('a', 'Mine'));
    expect(network.bodies(_savePlan).last['base_version'], 9);
  });

  test('a failed save puts the plan back', () async {
    await open(plan: twoTasks);
    network.answers[_savePlan] = (_) =>
        const Refused(500, NetworkFailureType.server);
    await expectLater(
      page().edit((e) => e.renameTask('a', 'Mine')),
      failsWith(NetworkFailureType.server),
    );
    expect(shown().plan.task('a')!.title, 'a');
    expect(network.count(_read), 1);
  });

  test('undo restores the plan on the newest version', () async {
    await open(plan: twoTasks);
    final undo = await page().edit((e) => e.removeTask('a'));
    expect(shown().plan.task('a'), isNull);
    await undo();
    expect(shown().plan.task('a'), isNotNull);
    expect(network.bodies(_savePlan).last['base_version'], 4);
  });

  test('undo never writes over a later change', () async {
    await open(plan: twoTasks);
    final undo = await page().edit((e) => e.renameTask('a', 'One'));
    await page().edit((e) => e.renameTask('b', 'Two'));
    await expectLater(undo(), failsWith(NetworkFailureType.conflict));
    expect(network.count(_savePlan), 2);
  });

  test('a member saves their own progress as one task', () async {
    await open(project: asMember, plan: twoTasks);
    await page().edit((e) => e.moveTask('b', PlanTaskState.doing));
    expect(network.count(_savePlan), 0);
    final body = network.bodies('PUT /project/update-plan-task/p1/b/').single;
    expect(body['base_version'], 3);
    expect((body['task'] as Map)['state'], 'doing');
    expect(body['log'], isNotEmpty);
    expect(shown().plan.task('b')!.state, PlanTaskState.doing);
  });

  test('a member cannot change the plan or other people\'s work', () async {
    await open(project: asMember, plan: twoTasks);
    await expectLater(
      page().edit((e) => e.renameTask('b', 'x')),
      throwsA(isA<PlanNotAllowed>()),
    );
    await expectLater(
      page().edit((e) => e.moveTask('a', PlanTaskState.doing)),
      throwsA(isA<PlanNotAllowed>()),
    );
    expect(network.count(_savePlan), 0);
  });

  test('reviews go to the server with a reason', () async {
    await open(plan: twoTasks);
    const call = 'POST /project/deliverable-action/p1/d/';
    network.answers[call] = (_) => {...twoTasks, 'version': 4};
    await page().act('d', DeliverableAction.accept);
    await page().act('d', DeliverableAction.giveBack, reason: ' Too big ');
    final [accept, back] = network.bodies(call);
    expect((accept['action'], accept['base_version']), ('accept', 3));
    expect((back['reason'], back['base_version']), ('Too big', 4));
  });

  test('a new owner reads the project again', () async {
    await open(plan: twoTasks);
    network.answers['PUT /project/update-project/p1/'] = (_) => projectJson();
    await page().updateProject(const ProjectChange(ownerId: 'ada'));
    expect(network.bodies('PUT /project/update-project/p1/').single, {
      'owner_id': 'ada',
    });
    expect(network.count('GET /project/get-project/p1/'), 2);
  });

  test('a new start moves the plan with the project', () async {
    await open(plan: twoTasks);
    network.answers['PUT /project/update-project/p1/'] = (_) => projectJson();
    await page().updateProject(
      ProjectChange(name: 'Site', start: DateTime(2026, 11, 23)),
      outcome: 'Live site',
      start: DateTime(2026, 11, 23),
    );
    final sent = network.bodies(_savePlan).single['plan'] as Map;
    expect(sent['start'], '2026-11-23');
    expect(sent['outcome'], 'Live site');
  });

  test('a duplicate invoice saves nothing', () async {
    await open(plan: {...twoTasks, 'mode': 'Advanced'});
    Future<bool> add() => page().tryEdit(
      (e) => e.addEntry(
        kind: EntryKind.actual,
        amount: 10,
        label: 'Paint',
        invoice: 'INV-1',
      ),
    );
    expect(await add(), isTrue);
    expect(await add(), isFalse);
    expect(network.count(_savePlan), 1);
  });

  test('a plan without a version is an error, not an empty project', () async {
    network = projectNetwork();
    network.answers[_read] = (_) => <String, dynamic>{'oops': 1};
    c = liveContainer(network);
    final sub = c.listen(projectDetailProvider('p1'), (_, _) {});
    addTearDown(sub.close);
    await expectLater(
      c.read(projectDetailProvider('p1').future),
      failsWith(NetworkFailureType.invalidResponse),
    );
  });
}
