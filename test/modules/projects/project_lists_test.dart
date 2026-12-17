import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sabi_pipu_tms/core/network/api_response.dart';
import 'package:sabi_pipu_tms/modules/projects/application/project_detail_controller.dart';
import 'package:sabi_pipu_tms/modules/projects/application/project_members_controller.dart';
import 'package:sabi_pipu_tms/modules/projects/application/project_templates_controller.dart';
import 'package:sabi_pipu_tms/modules/projects/application/projects_controller.dart';
import 'package:sabi_pipu_tms/modules/projects/domain/project.dart';
import 'package:sabi_pipu_tms/modules/projects/domain/project_templates.dart';
import 'package:sabi_pipu_tms/modules/projects/domain/work_plan.dart';

import 'project_fixtures.dart';

void main() {
  late FakeNetwork network;
  late ProviderContainer c;
  setUp(() {
    network = FakeNetwork({
      'GET /project/list-plans/ws/': (_) => {
        'items': [
          planJson({
            'draft': false,
            'accept_owner': 'me',
            'deliverables': [
              deliverableJson('d', {
                'name': 'Design',
                'owner': 'ada',
                'state': 'submitted',
              }),
            ],
          }),
          planJson({
            'project_id': 'p2',
            'draft': true,
            'deliverables': [
              deliverableJson('d', {'owner': 'ada', 'state': 'submitted'}),
            ],
          }),
        ],
      },
      'GET /project/list-projects/ws/': (_) => {
        'items': [
          projectJson(),
          projectJson({'id': 'p2', 'name': 'Draft one'}),
        ],
      },
      'GET /workspace/list-members/ws/': (_) => {
        'items': [
          {'user': person('ada', 'Ada'), 'is_guest': false},
          {'user': person('zoe', 'Zoe'), 'is_guest': true},
        ],
      },
      'GET /project/list-leave/ws/': (_) => {
        'items': [
          {'person': 'ada', 'from': '2026-12-01', 'to': '2026-12-03'},
          {'person': 'ada', 'from': 'soon'},
        ],
      },
    });
    c = liveContainer(network);
  });

  Future<T> read<T>(FutureProvider<T> provider) {
    final sub = c.listen(provider.future, (_, _) {});
    addTearDown(sub.close);
    return c.read(provider.future);
  }

  test('work waiting for me leaves out drafts and names its sender', () async {
    final all = await read(projectReviewsProvider);
    final r = all.single;
    expect(
      (r.projectId, r.project, r.name, r.from),
      ('p1', 'Portal', 'Design', 'Ada Obi'),
    );
  });

  test('workload reads every plan and the dated leave', () async {
    final all = await read(projectCapacityProvider);
    expect(all.plans.map((p) => p.name), ['Portal', 'Draft one']);
    expect(all.leave.single.person, 'ada');
  });

  test('guests are not offered for a project', () async {
    expect((await read(projectPeopleProvider)).map((p) => p.id), ['ada']);
  });

  test('a filter asks the server, the rest is done here', () async {
    await read(
      projectListProvider((
        mine: true,
        teamId: 't1',
        ownerId: null,
        confidential: true,
      )),
    );
    expect(
      network.sent.firstWhere((s) => s.path.contains('list-projects')).query,
      {
        'page_size': 100,
        'mine': true,
        'team_id': 't1',
        'visibility': 'confidential',
      },
    );
    ProjectItem item(String name, String mode, int day) => ProjectItem(
      id: name,
      name: name,
      health: ProjectHealth.onTrack,
      owner: '',
      mode: mode,
      createdAt: DateTime(2026, 1, day),
    );
    final items = [item('Beta', 'Simple', 1), item('alpha', 'Advanced', 2)];
    List<String> names(ProjectListView v) => [
      for (final p in v.apply(items)) p.name,
    ];
    const view = ProjectListView();
    expect(names(view), ['alpha', 'Beta']);
    expect(names(view.copyWith(sort: ProjectSort.oldest)), ['Beta', 'alpha']);
    expect(names(view.copyWith(query: ' BET ')), ['Beta']);
    expect(names(view.copyWith(mode: () => 'Advanced')), ['alpha']);
  });

  test('templates are listed, made, replaced and deleted', () async {
    final mine = builtInTemplate('website')!
        .asTemplate()
        .copyWith(id: 't1', key: 't1', name: 'Ours', custom: true)
        .toJson();
    network.answers.addAll({
      'GET /project/list-templates/ws/': (_) => {
        'items': [mine],
      },
      'POST /project/save-template/ws/': (s) => {
        ...s.data! as Map<String, dynamic>,
        'id': 't2',
        'key': 't2',
      },
      'DELETE /project/delete-template/t1/': (_) => null,
    });
    final sub = c.listen(projectTemplatesProvider, (_, _) {});
    addTearDown(sub.close);
    final all = await c.read(projectTemplatesProvider.future);
    expect((all.single.name, all.single.custom), ('Ours', true));
    final templates = c.read(projectTemplatesProvider.notifier);
    final made = await templates.create(all.single, ' Copy ');
    expect(made.id, 't2');
    await templates.replace(all.single, all.single);
    final [create, replace] = network.bodies('POST /project/save-template/ws/');
    expect((create['id'], create['name']), (null, 'Copy'));
    expect((replace['id'], replace['name']), ('t1', 'Ours'));
    await c.read(projectTemplatesProvider.future);
    await templates.remove(all.single);
    expect(c.read(projectTemplatesProvider).requireValue, isEmpty);
    network.answers['POST /project/save-template/ws/'] = (_) => Refused.stale;
    await expectLater(
      templates.create(all.single, 'Copy'),
      failsWith(NetworkFailureType.conflict),
    );
  });
}
