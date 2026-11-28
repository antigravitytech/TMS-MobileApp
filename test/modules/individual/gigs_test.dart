import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sabi_pipu_tms/core/config/environment.dart';
import 'package:sabi_pipu_tms/core/network/api_response.dart';
import 'package:sabi_pipu_tms/core/network/network_calls_repository.dart';
import 'package:sabi_pipu_tms/modules/authentication/domain/account.dart';
import 'package:sabi_pipu_tms/modules/home/application/live_home.dart';
import 'package:sabi_pipu_tms/modules/individual/application/gigs_controller.dart';
import 'package:sabi_pipu_tms/modules/individual/data/gigs_repository.dart';

const _draft = (
  name: 'Logo design',
  description: 'A new mark',
  milestones: ['Brief', 'Concepts', 'Final files'],
  client: 'New client',
);

void main() {
  test('a project and its milestones read as a gig', () {
    final gig = gigFromJson(
      {
        'id': 'p1',
        'name': 'Rebrand',
        'description': 'New look',
        'health': 'at_risk',
        'next_milestone': {'name': 'Concepts'},
        'stats': {'progress': 40.0, 'first_time_right_rate': 75.0},
      },
      [
        {'name': 'Concepts', 'due_date': '2026-12-04', 'position': 1},
        {
          'name': 'Brief',
          'due_date': '2026-11-30',
          'position': 0,
          'task_count': 2,
          'progress': 100.0,
        },
      ],
    );
    expect((gig.title, gig.notes), ('Rebrand', 'New look'));
    expect(gig.atRisk, isTrue);
    expect(gig.milestones, ['Brief', 'Concepts']);
    expect(gig.milestoneState(0), MilestoneState.done);
    // The next milestone of an at-risk gig is late.
    expect(gig.milestoneState(1), MilestoneState.late);
    expect(gig.milestoneDate(1), DateTime(2026, 12, 4));
    expect((gig.tasksDone, gig.acceptedDelivery), (.4, .75));
  });

  group('live gigs', () {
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
              'name': 'Studio',
              'kind': 'individual',
              'approval_status': 'approved',
            }),
          ),
        ],
      );
    });

    test('lists my projects with each one\'s milestones', () async {
      final gigs = await c.read(gigsRepositoryProvider).gigs('ws');
      expect(transport.reads, {
        '/project/list-projects/ws/': {'mine': true, 'page_size': 100},
        '/project/list-milestones/p1/': {'page_size': 100},
      });
      expect(gigs.single.milestones, ['Brief']);
    });

    test('starting a gig creates the project then its milestones', () async {
      final sub = c.listen(gigsProvider('ws'), (_, _) {});
      addTearDown(sub.close);
      await c.read(gigsProvider('ws').future);
      final outcome = await c.read(gigsProvider('ws').notifier).start(_draft);
      expect(outcome, GigOutcome.saved);
      expect(transport.writes.map((w) => w.$1), [
        '/project/create-project/ws/',
        '/project/create-milestone/new/',
        '/project/create-milestone/new/',
        '/project/create-milestone/new/',
      ]);
      final project = transport.writes.first.$2! as Map;
      expect(project['name'], 'Logo design');
      expect(project['health'], 'on_track');
      expect(project.containsKey('client'), isFalse);
      final last = transport.writes.last.$2! as Map;
      expect((last['name'], last['position']), ('Final files', 2));
      // The new gig shows first without reloading.
      final gigs = c.read(gigsProvider('ws')).requireValue;
      expect(gigs.first.title, 'Logo design');
      expect(gigs.first.milestones, ['Brief', 'Concepts', 'Final files']);
      expect(transport.reads.length, 2);
    });

    test('milestones can\'t be ticked by hand', () async {
      final sub = c.listen(gigsProvider('ws'), (_, _) {});
      addTearDown(sub.close);
      final gig = (await c.read(gigsProvider('ws').future)).single;
      final outcome = await c
          .read(gigsProvider('ws').notifier)
          .toggleMilestone(gig, 'Brief');
      expect(outcome, GigOutcome.fromTasks);
      expect(transport.writes, isEmpty);
    });

    test('a failed start reports failure', () async {
      transport.failWrites = true;
      final sub = c.listen(gigsProvider('ws'), (_, _) {});
      addTearDown(sub.close);
      await c.read(gigsProvider('ws').future);
      expect(
        await c.read(gigsProvider('ws').notifier).start(_draft),
        GigOutcome.failed,
      );
      expect(c.read(gigsProvider('ws')).requireValue, hasLength(1));
    });
  });
}

class _Transport implements NetworkCallsRepository {
  final reads = <String, Map<String, dynamic>?>{};
  final writes = <(String, Object?)>[];
  bool failWrites = false;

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
    reads[path] = queryParameters;
    final Object body = path.contains('list-projects')
        ? {
            'items': [
              {'id': 'p1', 'name': 'Rebrand', 'health': 'on_track'},
            ],
          }
        : {
            'items': [
              {'name': 'Brief', 'due_date': '2026-11-30', 'position': 0},
            ],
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
    if (failWrites) {
      return ApiResponse<T>.error(
        'boom',
        failureType: NetworkFailureType.server,
      );
    }
    writes.add((path, data));
    final fields = data! as Map<String, dynamic>;
    final Object body = path.contains('create-project')
        ? {'id': 'new', 'name': fields['name'], 'health': 'on_track'}
        : {...fields};
    return ApiResponse<T>.success(body as T);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
