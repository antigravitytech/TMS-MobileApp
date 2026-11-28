import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sabi_pipu_tms/core/config/environment.dart';
import 'package:sabi_pipu_tms/core/network/api_response.dart';
import 'package:sabi_pipu_tms/core/network/network_calls_repository.dart';
import 'package:sabi_pipu_tms/modules/authentication/domain/account.dart';
import 'package:sabi_pipu_tms/modules/family/application/family_space.dart';
import 'package:sabi_pipu_tms/modules/home/application/live_home.dart';
import 'package:sabi_pipu_tms/modules/rewards/application/rewards_controller.dart';
import 'package:sabi_pipu_tms/modules/workspace/application/workspace_writer.dart';
import 'package:sabi_pipu_tms/modules/workspace/domain/local_workspace.dart';
import 'package:sabi_pipu_tms/modules/workspace/domain/workspace_kind.dart';

void main() {
  late _Transport transport;
  late ProviderContainer c;

  setUp(() {
    transport = _Transport();
    c = ProviderContainer.test(
      overrides: [
        environmentProvider.overrideWithValue(
          const AppEnvironment(source: DataSource.live),
        ),
        networkCallsRepositoryProvider.overrideWithValue(transport),
        activeLiveWorkspaceProvider.overrideWithValue(
          AccountWorkspace.fromJson({
            'id': 'fam',
            'name': 'The Adeyemis',
            'kind': 'family',
            'approval_status': 'approved',
          }),
        ),
      ],
    );
  });

  Future<FamilySpace> load() async {
    final sub = c.listen(familySpaceProvider('fam'), (_, _) {});
    addTearDown(sub.close);
    await c.read(familySpaceProvider('fam').future);
    return c.read(familySpaceProvider('fam').notifier);
  }

  LocalWorkspace space() =>
      c.read(familySpaceProvider('fam')).requireValue.space;
  WorkspaceRecord one(WorkspaceSection s) => space().items(s).single;

  test('the hub loads six sources and projects the family', () async {
    await load();
    expect(transport.reads, {
      '/home/get-space/fam/',
      '/home/get-family/fam/',
      '/school/list-items/fam/',
      '/workspace/list-members/fam/',
      '/workspace/get-workspace/fam/',
      '/people/my-context/fam/',
    });
    final hub = c.read(familySpaceProvider('fam')).requireValue;
    expect(hub.canManage, isTrue);
    final people = space().items(WorkspaceSection.household);
    expect(people.map((p) => (p.title, p.fields['householdRole'])), [
      ('Mama Bisi', 'head'),
      ('Tobi Adeyemi', 'child'),
      ('Kwame', 'driver'),
    ]);
    expect(space().availablePoints('Tobi'), 140);
    final errand = one(WorkspaceSection.errands);
    expect(
      (errand.person, errand.amount, errand.flagged),
      ('Kwame', 2000000, false),
    );
    final visitor = one(WorkspaceSection.visitors);
    expect(
      (visitor.title, visitor.status),
      ('Mr Okon', WorkspaceStatus.pending),
    );
    final reward = one(WorkspaceSection.rewards);
    expect((reward.title, reward.points), ('Ice cream outing', 120));
  });

  test('errands are said and closed with family actions', () async {
    final hub = await load();
    await hub.saveRecord(
      'fam',
      const WorkspaceRecord(
        id: '',
        section: WorkspaceSection.errands,
        title: 'Buy bread',
        person: 'Kwame',
        amount: 500000,
      ),
    );
    expect(transport.writes.last, {
      'action': 'add_errand',
      'who': 'Kwame',
      'title': 'Buy bread',
      'issued': '5000.00',
    });
    await hub.updateRecord(
      'fam',
      'e1',
      (r) => r.copyWith(flagged: true, status: WorkspaceStatus.done),
    );
    expect(transport.writes.last, {
      'action': 'change_received',
      'errand_id': 'e1',
    });
    expect(one(WorkspaceSection.errands).flagged, isTrue);
  });

  test('a gate visitor is let in or asked to wait', () async {
    final hub = await load();
    await hub.updateRecord(
      'fam',
      'v1',
      (r) => r.copyWith(status: WorkspaceStatus.confirmed),
    );
    expect(transport.writes.last, {
      'action': 'visitor',
      'decision': 'allowed',
      'visitor_id': 'v1',
    });
    expect(one(WorkspaceSection.visitors).status, WorkspaceStatus.confirmed);
    await hub.saveRecord(
      'fam',
      const WorkspaceRecord(
        id: '',
        section: WorkspaceSection.visitors,
        title: 'Plumber',
      ),
    );
    expect(transport.writes.last, {'action': 'add_visitor', 'name': 'Plumber'});
  });

  test('other edits are refused before any request', () async {
    final hub = await load();
    await expectLater(
      hub.updateRecord('fam', 'e1', (r) => r.copyWith(person: 'Sule')),
      throwsA(isA<WorkspaceChangeUnavailable>()),
    );
    await expectLater(
      hub.recordPayment('fam', 'e1', 100),
      throwsA(isA<WorkspaceChangeUnavailable>()),
    );
    expect(transport.writes, isEmpty);
  });

  test('rewards spend the child\'s points and new rewards are added', () async {
    final rewards = c.listen(rewardsViewProvider('fam'), (_, _) {});
    addTearDown(rewards.close);
    final ctl = c.listen(rewardsControllerProvider('fam'), (_, _) {});
    addTearDown(ctl.close);
    await load();
    final view = c.read(rewardsViewProvider('fam'));
    expect((view.child, view.childPoints), ('Tobi', 140));
    final actions = c.read(rewardsControllerProvider('fam').notifier);
    expect(await actions.give(view.rewards.single, view.child), isTrue);
    expect(transport.writes.last, {
      'action': 'redeem',
      'user_id': 'u-tobi',
      'reward_id': 'r1',
    });
    expect(c.read(rewardsViewProvider('fam')).childPoints, 20);
    expect(await actions.addReward(' Movie night ', 200), isTrue);
    expect(transport.writes.last, {
      'action': 'add_reward',
      'name': 'Movie night',
      'cost': 200,
    });
    expect(await actions.addReward('Nothing', 0), isFalse);
  });

  test('points go to app users only', () async {
    final hub = await load();
    await hub.award(hub.person('Tobi')!, 15);
    expect(transport.writes.last, {
      'action': 'award_points',
      'user_id': 'u-tobi',
      'amount': 15,
    });
    expect(space().availablePoints('Tobi'), 155);
    await expectLater(
      hub.award(hub.person('Kwame')!, 5),
      throwsA(isA<AccountFailure>()),
    );
  });
}

class _Transport implements NetworkCallsRepository {
  final reads = <String>{};
  final writes = <Map>[];
  int points = 140;
  String errandState = 'open';
  String visitorState = 'waiting';
  final rewards = <Map<String, dynamic>>[
    {'id': 'r1', 'name': 'Ice cream outing', 'cost': 120},
  ];

  Map<String, dynamic> _family() => {
    'errands': [
      {
        'id': 'e1',
        'who': 'Kwame',
        'title': 'Market run',
        'issued': '20000.00',
        'spent': '0',
        'state': errandState,
      },
    ],
    'points': [
      {'user_id': 'u-tobi', 'points': points},
    ],
    'rewards': rewards,
    'visitor': {
      'id': 'v1',
      'name': 'Mr Okon',
      'at': '2026-11-27T09:00:00Z',
      'state': visitorState,
      'logged_by': 'Security',
    },
  };

  @override
  Future<ApiResponse<T>> get<T>(
    String path, {
    Object? data,
    Map<String, dynamic>? queryParameters,
    bool withToken = true,
    CancelToken? cancelToken,
    bool logResponse = false,
    void Function(int, int)? onReceiveProgress,
  }) async {
    reads.add(path);
    final Object body = switch (path) {
      '/home/get-space/fam/' => {'kind': 'family', 'modules': <Object>[]},
      '/home/get-family/fam/' => _family(),
      '/school/list-items/fam/' => <Object>[],
      '/workspace/list-members/fam/' => {
        'items': [
          {
            'role': 'owner',
            'user': {'id': 'u-mama', 'first_name': 'Mama', 'last_name': 'Bisi'},
          },
          {
            'role': 'member',
            'user': {
              'id': 'u-tobi',
              'first_name': 'Tobi',
              'last_name': 'Adeyemi',
            },
          },
        ],
      },
      '/workspace/get-workspace/fam/' => {
        'name': 'The Adeyemis',
        'setup': {
          'members': [
            {'name': 'Kwame', 'type': 'driver'},
          ],
        },
      },
      _ => {'role': 'owner'},
    };
    return ApiResponse<T>.success(body as T);
  }

  @override
  Future<ApiResponse<T>> post<T>(
    String path, {
    Object? data,
    Map<String, dynamic>? queryParameters,
    bool withToken = true,
    CancelToken? cancelToken,
    bool logResponse = false,
    void Function(int, int)? onSendProgress,
    void Function(int, int)? onReceiveProgress,
    ResponseType? responseType,
  }) async {
    final body = data! as Map;
    writes.add(body);
    switch (body['action']) {
      case 'change_received':
        errandState = 'closed';
      case 'visitor':
        visitorState = body['decision'] as String;
      case 'redeem':
        points -= 120;
      case 'award_points':
        points += body['amount'] as int;
      case 'add_reward':
        rewards.add({'id': 'r2', 'name': body['name'], 'cost': body['cost']});
    }
    return ApiResponse<T>.success(_family() as T);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
