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
import 'package:sabi_pipu_tms/modules/projects/domain/project.dart';
import 'package:sabi_pipu_tms/modules/workspace/domain/local_workspace.dart';

const _draft = (
  name: 'Logo design',
  description: 'A new mark',
  milestones: ['Brief', 'Concepts', 'Final files'],
  client: 'New client',
);

final GigPlan _plan = (
  project: NewProjectRequest(
    name: 'Logo design',
    description: 'Final logo pack',
    ownerId: 'me',
    memberIds: const ['u2'],
    start: DateTime(2026, 12, 7),
    target: DateTime(2026, 12, 21),
    plan: const {
      'tasks': [
        {'id': 't1', 'title': 'Moodboard'},
      ],
    },
    approvalPolicy: 'pm',
  ),
  milestones: [
    (id: null, name: 'Concepts', due: DateTime(2026, 12, 10)),
    (id: null, name: 'Handover', due: DateTime(2026, 12, 21)),
  ],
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

  test(
    'Home watches the riskiest, then the most overdue, then the soonest',
    () {
      WorkspaceRecord gig(String id, Map<String, dynamic> extra) =>
          gigFromJson({'id': id, 'name': id, ...extra}, const []);
      final soon = gig('soon', {
        'next_milestone': {'name': 'A', 'due_date': '2026-12-12'},
      });
      final later = gig('later', {
        'next_milestone': {'name': 'B', 'due_date': '2026-12-30'},
      });
      final behind = gig('behind', {
        'stats': {'overdue_tasks': 3},
      });
      final risky = gig('risky', {'health': 'off_track'});
      expect(gigToWatch(const []), isNull);
      expect(gigToWatch([later, soon])?.id, 'soon');
      expect(gigToWatch([soon, behind])?.id, 'behind');
      expect(gigToWatch([soon, behind, risky])?.id, 'risky');
      expect(soon.nextDue, DateTime(2026, 12, 12));
    },
  );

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

    test(
      'a new gig creates the project, saves its plan, then milestones',
      () async {
        final sub = c.listen(gigsProvider('ws'), (_, _) {});
        addTearDown(sub.close);
        await c.read(gigsProvider('ws').future);
        final outcome = await c.read(gigsProvider('ws').notifier).create(_plan);
        expect(outcome, GigOutcome.saved);
        expect(transport.writes.map((w) => w.$1), [
          '/project/create-project/ws/',
          '/project/update-plan/new/',
          '/project/create-milestone/new/',
          '/project/create-milestone/new/',
        ]);
        final project = transport.writes.first.$2! as Map;
        expect(project['approval_policy'], 'pm');
        expect(project['owner_id'], 'me');
        expect(project['member_ids'], ['u2']);
        expect(project['description'], 'Final logo pack');
        expect(
          (project['start_date'], project['target_date']),
          ('2026-12-07', '2026-12-21'),
        );
        final plan = transport.writes[1].$2! as Map;
        expect(plan['base_version'], 1);
        expect((plan['plan'] as Map)['project_id'], 'new');
        expect((plan['plan'] as Map)['draft'], isFalse);
        expect((plan['plan'] as Map)['tasks'], hasLength(1));
        final last = transport.writes.last.$2! as Map;
        expect(
          (last['name'], last['due_date'], last['position']),
          ('Handover', '2026-12-21', 1),
        );
        final gigs = c.read(gigsProvider('ws')).requireValue;
        expect(gigs.first.title, 'Logo design');
        expect(gigs.first.milestones, ['Concepts', 'Handover']);
      },
    );

    test('a new gig whose plan fails still shows, and says so', () async {
      transport.failPlan = true;
      final sub = c.listen(gigsProvider('ws'), (_, _) {});
      addTearDown(sub.close);
      await c.read(gigsProvider('ws').future);
      final outcome = await c.read(gigsProvider('ws').notifier).create(_plan);
      expect(outcome, GigOutcome.planMissing);
      // The milestones are still added, so the card can show them.
      expect(transport.writes.where((w) => w.$1.contains('milestone')), [
        isA<(String, Object?)>(),
        isA<(String, Object?)>(),
      ]);
      expect(
        c.read(gigsProvider('ws')).requireValue.first.title,
        'Logo design',
      );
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
  bool failWrites = false, failPlan = false;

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
  Future<ApiResponse<T>> put<T>(
    String path, {
    Object? data,
    Map<String, dynamic>? queryParameters,
    bool withToken = true,
    CancelToken? cancelToken,
    bool logResponse = false,
    void Function(int, int)? onSendProgress,
    void Function(int, int)? onReceiveProgress,
  }) async {
    if (failWrites || failPlan) {
      return ApiResponse<T>.error(
        'boom',
        failureType: NetworkFailureType.server,
      );
    }
    writes.add((path, data));
    return ApiResponse<T>.success(<String, dynamic>{} as T);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
