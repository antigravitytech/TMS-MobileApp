import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sabi_pipu_tms/core/config/environment.dart';
import 'package:sabi_pipu_tms/core/network/api_response.dart';
import 'package:sabi_pipu_tms/core/network/network_calls_repository.dart';
import 'package:sabi_pipu_tms/modules/authentication/application/account_session.dart';
import 'package:sabi_pipu_tms/modules/authentication/domain/account.dart';
import 'package:sabi_pipu_tms/modules/home/application/live_home.dart';
import 'package:sabi_pipu_tms/modules/teams/application/teams_controller.dart';
import 'package:sabi_pipu_tms/modules/teams/domain/team.dart';

void main() {
  test('the preview team has lanes, and lane moves are kept', () async {
    final c = ProviderContainer.test(
      overrides: [
        networkCallsRepositoryProvider.overrideWith(
          (_) => fail('The preview contacted the network'),
        ),
      ],
    );
    final sub = c.listen(teamDetailProvider('mock-tech'), (_, _) {});
    addTearDown(sub.close);
    final team = await c.read(teamDetailProvider('mock-tech').future);
    expect(team.lanes.map((l) => l.name), ['Frontend', 'Backend', 'UX', 'QA']);
    expect(team.members.first.lead, isTrue);
    final amaka = team.members.firstWhere((m) => m.name == 'Amaka Eze');
    await c
        .read(teamDetailProvider('mock-tech').notifier)
        .setLane(amaka, 'lane-qa');
    expect(
      c
          .read(teamDetailProvider('mock-tech'))
          .requireValue
          .members
          .firstWhere((m) => m.name == 'Amaka Eze')
          .laneId,
      'lane-qa',
    );
    c.invalidate(teamDetailProvider('mock-tech'));
    final again = await c.read(teamDetailProvider('mock-tech').future);
    expect(
      again.members.firstWhere((m) => m.name == 'Amaka Eze').laneId,
      'lane-qa',
    );
    expect(await c.read(teamTasksProvider('mock-tech').future), isNotEmpty);
    expect(
      await c.read(teamRoutinesProvider('mock-tech').future),
      hasLength(3),
    );
  });

  group('live team page', () {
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
              'id': 'ws',
              'name': 'Acme',
              'kind': 'business',
              'approval_status': 'approved',
            }),
          ),
        ],
      );
      c
          .read(accountSessionProvider.notifier)
          .update(
            const Account(
              id: 'tunde',
              email: 'tunde@example.test',
              firstName: 'Tunde',
              lastName: 'Bakare',
              verified: true,
            ),
          );
    });

    test('get-team gives lanes, members and stats', () async {
      final sub = c.listen(teamDetailProvider('t1'), (_, _) {});
      addTearDown(sub.close);
      final team = await c.read(teamDetailProvider('t1').future);
      expect(transport.reads.first, '/team/get-team/t1/');
      expect(team.leadName, 'Chioma Okafor');
      expect(team.lanes.single.name, 'Backend');
      expect(team.members.map((m) => (m.name, m.lead, m.laneId)), [
        ('Chioma Okafor', true, null),
        ('Tunde Bakare', false, 'l1'),
      ]);
      expect(team.stats.onTime, 84.5);
      expect(team.stats.completedMonth, 12);
      // Tunde is neither lead nor admin.
      expect(c.read(teamCanManageProvider('t1')), isFalse);
    });

    test('a lane change is sent, and goes back if refused', () async {
      final sub = c.listen(teamDetailProvider('t1'), (_, _) {});
      addTearDown(sub.close);
      final team = await c.read(teamDetailProvider('t1').future);
      final tunde = team.members.last;
      final notifier = c.read(teamDetailProvider('t1').notifier);
      await notifier.setLane(tunde, null);
      expect(transport.laneSave?.$1, '/team/set-member-lane/t1/m2/');
      expect(transport.laneSave?.$2, {'lane_id': null});
      transport.refuse = true;
      final now = c.read(teamDetailProvider('t1')).requireValue.members.last;
      await expectLater(
        notifier.setLane(now, 'l1'),
        throwsA(isA<AccountFailure>()),
      );
      expect(
        c.read(teamDetailProvider('t1')).requireValue.members.last.laneId,
        isNull,
      );
    });

    test('team settings send what the web sends, then reload', () async {
      final sub = c.listen(teamDetailProvider('t1'), (_, _) {});
      addTearDown(sub.close);
      final team = await c.read(teamDetailProvider('t1').future);
      final notifier = c.read(teamDetailProvider('t1').notifier);
      expect(
        () => notifier.edit(name: '  ', description: ''),
        throwsA(TeamInputError.name),
      );
      await notifier.edit(name: ' Platform ', description: '  ');
      await notifier.setLead('tunde');
      await notifier.addMembers(['ada', 'jo']);
      await notifier.removeMember(team.members.last);
      await notifier.createLane(' QA ');
      await notifier.delete();
      expect(
        [for (final w in transport.writes) w.$1],
        [
          'put /team/update-team/t1/',
          'patch /team/set-lead/t1/',
          'post /team/add-member/t1/',
          'post /team/add-member/t1/',
          'delete /team/remove-member/t1/m2/',
          'post /team/create-lane/t1/',
          'delete /team/delete-team/t1/',
        ],
      );
      expect(
        [for (final w in transport.writes) w.$2],
        [
          {'name': 'Platform', 'description': null},
          {'user_id': 'tunde'},
          {'user_id': 'ada'},
          {'user_id': 'jo'},
          null,
          {'name': 'QA'},
          null,
        ],
      );
      // Each change reloads the team.
      await c.read(teamDetailProvider('t1').future);
      expect(
        transport.reads.where((r) => r == '/team/get-team/t1/').length,
        greaterThan(1),
      );
    });

    test('tabs ask for the team\'s tasks, routines and files', () async {
      await c.read(teamTasksProvider('t1').future);
      expect(transport.queries['/task/list-tasks/ws/'], {
        'scope': 'all',
        'team_id': 't1',
        'status': ['not_started', 'in_progress', 'submitted', 'returned'],
        'sort_by': 'due',
        'sort_dir': 'asc',
        'page_size': 100,
      });
      final routines = await c.read(teamRoutinesProvider('t1').future);
      expect(routines.single.completion, 92);
      expect(transport.queries['/routine/list-routines/ws/'], {
        'team_id': 't1',
        'page_size': 100,
      });
      final files = await c.read(teamFilesProvider('t1').future);
      expect(
        (files.single.name, files.single.uploader, files.single.taskId),
        ('tests.pdf', 'Tunde Bakare', 'task1'),
      );
    });
  });
}

Map<String, dynamic> _user(String id, String first, String last) => {
  'id': id,
  'first_name': first,
  'last_name': last,
};

class _Transport implements NetworkCallsRepository {
  final reads = <String>[];
  final queries = <String, Map<String, dynamic>?>{};
  (String, Object?)? laneSave;
  var refuse = false;

  /// `verb path` and body of each team change, in order.
  final writes = <(String, Object?)>[];

  ApiResponse<T> _wrote<T>(String verb, String path, Object? data) {
    writes.add(('$verb $path', data));
    return ApiResponse<T>.success(<String, dynamic>{} as T);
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
  }) async => _wrote('post', path, data);

  @override
  Future<ApiResponse<T>> put<T>(
    String path, {
    Object? data,
    Map<String, dynamic>? queryParameters,
    bool withToken = true,
    CancelToken? cancelToken,
    bool logResponse = false,
    void Function(int, int)? onSendProgress,
    void Function(int, int)? onReceiveProgress,
  }) async => _wrote('put', path, data);

  @override
  Future<ApiResponse<T>> delete<T>(
    String path, {
    Object? data,
    Map<String, dynamic>? queryParameters,
    bool withToken = true,
    CancelToken? cancelToken,
    bool logResponse = false,
  }) async => _wrote('delete', path, data);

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
    queries[path] = queryParameters;
    final Object body = switch (path) {
      '/team/get-team/t1/' => {
        'id': 't1',
        'name': 'Tech Team',
        'color': '#6658c0',
        'lead': _user('chioma', 'Chioma', 'Okafor'),
        'stats': {'completed_this_month': 12, 'on_time_rate': 84.5},
        'lanes': [
          {'id': 'l1', 'name': 'Backend'},
        ],
        'members': [
          {
            'id': 'm2',
            'user': _user('tunde', 'Tunde', 'Bakare'),
            'role': 'member',
            'in_progress_tasks': 2,
            'lane': {'id': 'l1', 'name': 'Backend'},
          },
          {
            'id': 'm1',
            'user': _user('chioma', 'Chioma', 'Okafor'),
            'role': 'lead',
            'in_progress_tasks': 1,
            'lane': null,
          },
        ],
      },
      '/task/list-tasks/ws/' => {'items': []},
      '/routine/list-routines/ws/' => {
        'items': [
          {
            'id': 'r1',
            'title': 'Daily Status Update',
            'frequency': 'weekdays',
            'due_time': '17:00',
            'active': true,
            'completion_rate': 92.0,
          },
        ],
      },
      '/file/list-files/ws/' => {
        'items': [
          {
            'id': 'f1',
            'file_name': 'tests.pdf',
            'uploaded_by': _user('tunde', 'Tunde', 'Bakare'),
            'task': {'id': 'task1'},
            'created_at': '2026-10-24T08:20:00Z',
          },
        ],
      },
      '/workspace/my-role/ws/' => {'role': 'member'},
      _ => fail('Unexpected read $path'),
    };
    return ApiResponse<T>.success(body as T);
  }

  @override
  Future<ApiResponse<T>> patch<T>(
    String path, {
    Object? data,
    Map<String, dynamic>? queryParameters,
    bool withToken = true,
    CancelToken? cancelToken,
    bool logResponse = false,
  }) async {
    if (refuse) {
      return ApiResponse<T>.error(
        'Fixture refusal',
        failureType: NetworkFailureType.forbidden,
      );
    }
    laneSave = (path, data);
    writes.add(('patch $path', data));
    return ApiResponse<T>.success(<String, dynamic>{} as T);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
