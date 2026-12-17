import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sabi_pipu_tms/core/network/api_response.dart';
import 'package:sabi_pipu_tms/modules/authentication/domain/account.dart';
import 'package:sabi_pipu_tms/modules/home/application/live_home.dart';
import 'package:sabi_pipu_tms/modules/projects/application/project_detail_controller.dart';
import 'package:sabi_pipu_tms/modules/projects/application/project_members_controller.dart';
import 'package:sabi_pipu_tms/modules/projects/domain/project_detail.dart';
import 'package:sabi_pipu_tms/modules/projects/domain/project_members.dart';

import 'project_fixtures.dart';

void main() {
  late FakeNetwork network;
  late ProviderContainer c;

  Future<ProjectDetail> open([Map<String, dynamic>? plan]) async {
    network = projectNetwork(plan: plan);
    c = liveContainer(network);
    final sub = c.listen(projectDetailProvider('p1'), (_, _) {});
    addTearDown(sub.close);
    return c.read(projectDetailProvider('p1').future);
  }

  ProjectTeam team() => c.read(projectTeamProvider('p1'));
  ProjectMember ada(ProjectDetail p) =>
      p.info.members.firstWhere((m) => m.userId == 'ada');

  test('addresses are split, lowered and checked', () {
    final r = parseEmails('A@x.test, b@x.test;a@x.test\nnope');
    expect(r.emails, ['a@x.test', 'b@x.test', 'nope']);
    expect(r.bad, 'nope');
    expect(parseEmails('a@x.test').bad, isNull);
  });

  test('people who cannot be added are named and the rest join', () async {
    await open();
    network.answers['POST /project/add-member/p1/'] = (s) =>
        (s.data! as Map)['user_id'] == 'bad'
        ? const Refused(400, NetworkFailureType.validation)
        : null;
    final failed = await team().add(
      ['zoe', 'bad', 'tim'],
      role: 'reviewer',
      title: ' Design ',
    );
    expect(failed.map((f) => f.who), ['bad']);
    expect(network.bodies('POST /project/add-member/p1/').first, {
      'user_id': 'zoe',
      'role': 'reviewer',
      'title': 'Design',
    });
    expect(network.count('GET /project/get-project/p1/'), 2);
  });

  test('a role and a title change on their own', () async {
    final p = await open();
    const call = 'PUT /project/update-member/p1/member-ada/';
    network.answers[call] = (_) => null;
    await team().setRole(ada(p), 'team_lead');
    await team().setTitle(ada(p), ' ');
    expect(network.bodies(call), [
      {'role': 'team_lead'},
      {'title': null},
    ]);
  });

  test('someone leaving hands over their work first', () async {
    final p = await open(
      planJson({
        'deliverables': [
          deliverableJson('d', {'owner': 'ada', 'reviewer': 'me'}),
        ],
        'tasks': [
          taskJson('a', {'owner': 'ada'}),
          taskJson('b', {'owner': 'ada', 'state': 'done'}),
        ],
      }),
    );
    expect(unfinishedWork(p, 'ada'), 2);
    expect(unfinishedWork(p, 'ben'), 0);
    network.answers['DELETE /project/remove-member/p1/member-ada/'] = (_) =>
        null;
    await team().remove(ada(p), to: 'ben');
    final writes = [
      for (final s in network.sent)
        if (s.method != 'GET') s.path,
    ];
    expect(writes, [
      '/project/update-plan/p1/',
      '/project/remove-member/p1/member-ada/',
    ]);
    final sent = network.bodies('PUT /project/update-plan/p1/').single;
    final tasks = (sent['plan'] as Map)['tasks'] as List;
    expect([for (final t in tasks) t['owner']], ['ben', 'ada']);
  });

  test('the server can refuse to remove someone', () async {
    final p = await open();
    network.answers['DELETE /project/remove-member/p1/member-ada/'] = (_) =>
        Refused.stale;
    await expectLater(
      team().remove(ada(p)),
      failsWith(NetworkFailureType.conflict),
    );
  });

  test('invitations are sent, resent and cancelled', () async {
    await open();
    network.answers.addAll({
      'POST /project/invite-to-project/p1/': (_) => {
        'id': 'i1',
        'invite_url': 'https://app.test/i/1',
      },
      'POST /project/resend-project-invite/p1/i1/': (_) => {
        'invite_url': 'https://app.test/i/2',
      },
      'DELETE /project/cancel-project-invite/p1/i1/': (_) => null,
    });
    const invite = ProjectInvite(id: 'i1', email: 'zoe@x.test');
    expect(await team().invite([' Zoe@x.test '], 'viewer'), isEmpty);
    expect(network.bodies('POST /project/invite-to-project/p1/').single, {
      'email': 'zoe@x.test',
      'role': 'viewer',
    });
    expect(await team().resend(invite), contains('/i/2'));
    await team().cancel(invite);
    expect(network.count('DELETE /project/cancel-project-invite/p1/i1/'), 1);
  });

  group('my invitations', () {
    setUp(() {
      network = FakeNetwork({
        'GET /project/list-my-invites/': (_) => {
          'items': [
            for (final t in ['t1', 't2'])
              {
                'token': t,
                'project_name': 'Gala',
                'project_color': '#6658c0',
                'workspace_name': 'Other',
                'invited_by': person('ada', 'Ada'),
                'role': 'member',
              },
          ],
        },
        'POST /project/respond-invite/t1/': (s) => {
          'project_id': 'p9',
          'workspace_id': 'ws',
        },
      });
      c = liveContainer(network);
    });

    test('accepting one leaves the other waiting', () async {
      final sub = c.listen(waitingInvitesProvider, (_, _) {});
      addTearDown(sub.close);
      final all = await c.read(myProjectInvitesProvider.future);
      expect(all.map((i) => i.from), ['Ada Obi', 'Ada Obi']);
      final joined = await c
          .read(myProjectInvitesProvider.notifier)
          .answer(all.first, accept: true);
      expect(joined?.projectId, 'p9');
      expect(network.bodies('POST /project/respond-invite/t1/').single, {
        'accept': true,
      });
      expect(c.read(waitingInvitesProvider).single.token, 't2');
      c.read(laterInvitesProvider.notifier).add('t2');
      expect(c.read(waitingInvitesProvider), isEmpty);
      expect(c.read(myProjectInvitesProvider).requireValue, hasLength(1));
    });

    test('joining switches to the project\'s workspace', () async {
      AccountWorkspace space(String id) => AccountWorkspace.fromJson({
        'id': id,
        'name': id,
        'kind': 'business',
        'approval_status': 'approved',
      });
      final live = liveContainer(network, spaces: [space('x'), space('ws')]);
      final sub = live.listen(myProjectInvitesProvider, (_, _) {});
      addTearDown(sub.close);
      final all = await live.read(myProjectInvitesProvider.future);
      await live
          .read(myProjectInvitesProvider.notifier)
          .answer(all.first, accept: true);
      expect(live.read(liveWorkspaceSelectionProvider), 'ws');
    });

    test('joining still counts when workspaces cannot be read', () async {
      final live = liveContainer(network, spaces: null);
      final sub = live.listen(myProjectInvitesProvider, (_, _) {});
      addTearDown(sub.close);
      final all = await live.read(myProjectInvitesProvider.future);
      final joined = await live
          .read(myProjectInvitesProvider.notifier)
          .answer(all.first, accept: true);
      expect(joined?.projectId, 'p9');
    });
  });
}
