import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sabi_pipu_tms/core/config/environment.dart';
import 'package:sabi_pipu_tms/core/network/api_response.dart';
import 'package:sabi_pipu_tms/core/network/network_calls_repository.dart';
import 'package:sabi_pipu_tms/core/services/shared_pref_service.dart';
import 'package:sabi_pipu_tms/modules/authentication/domain/account.dart';
import 'package:sabi_pipu_tms/modules/chores/application/chores_controller.dart';
import 'package:sabi_pipu_tms/modules/chores/data/chores_repository.dart';
import 'package:sabi_pipu_tms/modules/home/application/live_home.dart';
import 'package:sabi_pipu_tms/modules/workspace/domain/local_workspace.dart';
import 'package:sabi_pipu_tms/modules/workspace/domain/workspace_kind.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late _Transport transport;
  late ProviderContainer c;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await SharedPreferencesService.init();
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

  Future<ChoresController> load() async {
    final subs = [
      c.listen(choresBoardProvider('fam'), (_, _) {}),
      c.listen(choresControllerProvider('fam'), (_, _) {}),
      c.listen(choreItemsProvider('fam'), (_, _) {}),
    ];
    for (final sub in subs) {
      addTearDown(sub.close);
    }
    await c.read(choresBoardProvider('fam').future);
    return c.read(choresControllerProvider('fam').notifier);
  }

  WorkspaceRecord chore(String title) =>
      c.read(choreItemsProvider('fam')).firstWhere((r) => r.title == title);

  test('the household joins app users, setup people and points', () async {
    await load();
    expect(transport.reads, {
      '/home/get-space/fam/',
      '/home/get-family/fam/',
      '/workspace/list-members/fam/',
      '/workspace/get-workspace/fam/',
      '/people/my-context/fam/',
    });
    final board = c.read(choresBoardProvider('fam')).requireValue;
    expect(board.people.map((p) => (p.name, p.earns, p.kid)), [
      ('Mama Bisi', true, false),
      ('Tobi Adeyemi', true, true),
      ('Kwame', false, false),
    ]);
    expect(board.points, {'Tobi Adeyemi': 140});
    expect(board.star?.name, 'Tobi Adeyemi');
    final plates = chore('Wash the plates');
    expect((plates.person, plates.points), ('Tobi Adeyemi', 10));
    expect(plates.fields['member'], 'u-tobi');
  });

  test(
    'a new chore names its owner, links the user and sends points',
    () async {
      final chores = await load();
      chores.pickWho('Tobi Adeyemi');
      chores.stepPoints(5);
      expect(await chores.add(' Sweep ', 'Example'), ChoreAdded.added);
      final body = transport.writes.single.$2! as Map;
      expect((body['module'], body['action']), ('chores', 'add'));
      final fields = body['fields'] as Map;
      expect(fields['title'], 'Sweep');
      expect(fields['owner'], 'Tobi Adeyemi');
      expect(fields['member'], 'u-tobi');
      expect(fields['count'], 15);
      expect(fields['due'], DateTime.now().toIso8601String().split('T').first);
    },
  );

  test('a chore can be due on a picked day and carry a note', () async {
    final chores = await load();
    chores.pickWho('Tobi Adeyemi');
    chores.pickDue(DateTime(2027, 1, 15, 18, 30));
    chores.note('  Use the blue bucket ');
    expect(await chores.add('Wash the car', 'Example'), ChoreAdded.added);
    final fields = (transport.writes.single.$2! as Map)['fields'] as Map;
    expect(fields['due'], '2027-01-15');
    expect(fields['note'], 'Use the blue bucket');
  });

  test('a setup person gets no points; a live chore needs a name', () async {
    final chores = await load();
    expect(await chores.add('', 'Example'), ChoreAdded.invalid);
    chores.pickWho('Kwame');
    expect(c.read(choresControllerProvider('fam')).draft.points, 0);
    await chores.add('Wash the car', 'Example');
    final fields = (transport.writes.single.$2! as Map)['fields'] as Map;
    expect(fields.containsKey('member'), isFalse);
    expect(fields['count'], 0);
  });

  test('progress moves to doing, and a parent\'s tick awards once', () async {
    final chores = await load();
    expect(await chores.toggleStarted(chore('Wash the plates')), isTrue);
    expect((transport.writes.last.$2! as Map)['status'], 'doing');

    final plates = chore('Wash the plates');
    expect(await chores.toggle(plates), ChoreDone.earned);
    expect(transport.writes.map((w) => w.$1).toList().sublist(1), [
      '/home/space-action/fam/',
      '/home/family-action/fam/',
    ]);
    expect(transport.writes.last.$2, {
      'action': 'award_points',
      'user_id': 'u-tobi',
      'amount': 10,
    });
    expect(c.read(familyPointsProvider(('fam', 'Tobi Adeyemi'))), 150);

    // Reopening and ticking again doesn't award a second time.
    await chores.toggle(chore('Wash the plates'));
    transport.writes.clear();
    expect(await chores.toggle(chore('Wash the plates')), ChoreDone.earned);
    expect(transport.writes.map((w) => w.$1), ['/home/space-action/fam/']);
  });

  test('only parents award; setup people can\'t earn', () async {
    transport.role = 'member';
    final chores = await load();
    expect(
      await chores.toggle(chore('Wash the plates')),
      ChoreDone.needsParent,
    );
    expect(
      transport.writes.where((w) => w.$1.contains('family-action')),
      isEmpty,
    );
    expect(
      await chores.toggle(chore('Sweep the yard')),
      ChoreDone.needsAccount,
    );
  });

  test('a failed award can be retried without unticking', () async {
    final chores = await load();
    transport.failAward = true;
    expect(
      await chores.toggle(chore('Wash the plates')),
      ChoreDone.pointsFailed,
    );
    transport.failAward = false;
    expect(await chores.award(chore('Wash the plates')), ChoreDone.earned);
    expect(
      transport.writes.where((w) => w.$1.contains('family-action')),
      hasLength(1),
    );
  });

  test('due dates map to due codes', () {
    final wed = DateTime(2026, 11, 25);
    expect(choreDueKey(DateTime(2026, 11, 25), wed), 'today');
    expect(choreDueDate('tomorrow', wed), DateTime(2026, 11, 26));
    expect(choreDueDate('week', wed), DateTime(2026, 11, 29));
    expect(choreDueKey(DateTime(2026, 11, 26), wed), 'tomorrow');
    expect(choreDueKey(DateTime(2026, 11, 28), wed), 'week');
    expect(choreDueKey(DateTime(2026, 12, 3), wed), isNull);
    expect(WorkspaceSection.chores.view, WorkspaceView.review);
  });
}

class _Transport implements NetworkCallsRepository {
  final reads = <String>{};
  final writes = <(String, Object?)>[];
  String role = 'owner';
  bool failAward = false;
  int tobiPoints = 140;
  final status = <String, String>{'c1': 'open', 'c2': 'open'};

  Map<String, dynamic> _space() => {
    'kind': 'family',
    'modules': [
      {
        'type': 'checklist',
        'key': 'chores',
        'items': [
          {
            'id': 'c1',
            'title': 'Wash the plates',
            'owner': 'Tobi Adeyemi',
            'member_id': 'u-tobi',
            'count': 10,
            'status': status['c1'],
          },
          {
            'id': 'c2',
            'title': 'Sweep the yard',
            'owner': 'Kwame',
            'count': 5,
            'status': status['c2'],
          },
        ],
      },
    ],
  };

  Map<String, dynamic> _family() => {
    'points': [
      {'user_id': 'u-tobi', 'points': tobiPoints},
    ],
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
      '/home/get-space/fam/' => _space(),
      '/home/get-family/fam/' => _family(),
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
        'setup': {
          'members': [
            {'name': 'Kwame', 'type': 'driver'},
            {'name': 'Tobi Adeyemi', 'type': 'child'},
          ],
        },
      },
      _ => {'role': role},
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
    if (path.contains('family-action')) {
      if (failAward) {
        return ApiResponse<T>.error(
          'boom',
          failureType: NetworkFailureType.server,
        );
      }
      writes.add((path, data));
      tobiPoints += body['amount'] as int;
      return ApiResponse<T>.success(_family() as T);
    }
    writes.add((path, data));
    if (body['action'] == 'status') {
      status[body['item'] as String] = body['status'] as String;
    }
    return ApiResponse<T>.success(_space() as T);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
