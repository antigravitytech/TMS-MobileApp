import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sabi_pipu_tms/core/network/api_response.dart';
import 'package:sabi_pipu_tms/core/network/network_calls_repository.dart';
import 'package:sabi_pipu_tms/modules/authentication/domain/account.dart';
import 'package:sabi_pipu_tms/modules/projects/application/project_detail_controller.dart';
import 'package:sabi_pipu_tms/modules/projects/data/live_project_detail_repository.dart';
import 'package:sabi_pipu_tms/modules/projects/domain/project.dart';
import 'package:sabi_pipu_tms/modules/projects/domain/project_plan.dart';
import 'package:sabi_pipu_tms/modules/projects/domain/project_rules.dart';

ProjectDetail _plan({List<PlanTask>? tasks, DeliverableState? state}) {
  final monday = DateTime(2026, 11, 2);
  return ProjectDetail(
    id: 'p1',
    name: 'Portal',
    health: ProjectHealth.onTrack,
    me: 'u-me',
    people: const {'u-me': 'Me', 'u-ada': 'Ada'},
    acceptOwner: 'u-me',
    deliverables: [
      Deliverable(
        id: 'd1',
        name: 'Design',
        owner: 'u-ada',
        reviewer: 'u-me',
        state: state ?? DeliverableState.inProgress,
      ),
    ],
    tasks:
        tasks ??
        [
          PlanTask(
            id: 't1',
            title: 'Mockups',
            deliverable: 'd1',
            owner: 'u-ada',
            start: monday,
            duration: 8,
          ),
        ],
    milestones: [
      PlanMilestone(
        id: 'm1',
        name: 'Design done',
        date: DateTime(2026, 11, 6),
        deliverables: const ['d1'],
      ),
    ],
  );
}

void main() {
  group('rules', () {
    test('working days skip weekends', () {
      expect(addWorkingDays(DateTime(2026, 11, 6), 1), DateTime(2026, 11, 9));
      expect(
        workingDaysBetween(DateTime(2026, 11, 6), DateTime(2026, 11, 11)),
        3,
      );
    });

    test('forecast lateness sets schedule health', () {
      final p = _plan();
      // Eight working days from Monday 2 Nov ends Wednesday 11 Nov.
      expect(milestoneForecast(p, p.milestones.single), DateTime(2026, 11, 11));
      expect(milestoneLate(p, p.milestones.single), 3);
      final h = healthCheck(p);
      expect((h.schedule, h.overall), (HealthLevel.amber, HealthLevel.amber));
      final blocked = _plan(
        tasks: [
          PlanTask(
            id: 't1',
            title: 'Mockups',
            deliverable: 'd1',
            owner: 'u-ada',
            start: DateTime(2026, 11, 2),
            state: PlanTaskState.blocked,
          ),
        ],
      );
      expect(healthCheck(blocked).overall, HealthLevel.red);
    });

    test('a submission waits on its reviewer', () {
      final p = _plan(state: DeliverableState.submitted);
      final actions = priorityActions(p, DateTime(2026, 11, 3));
      expect(actions.single.kind, PriorityKind.review);
      expect(needsAttention(p, DateTime(2026, 11, 3)), 1);
    });

    test('submit, return and resubmit raise the version', () {
      final now = DateTime(2026, 11, 3);
      var p = _plan();
      p = p.submit(p.deliverables.single, now);
      expect(p.deliverables.single.state, DeliverableState.submitted);
      expect(p.deliverables.single.version, 1);
      p = p.returnFor(p.deliverables.single, 'Add error states', now);
      expect(p.deliverables.single.returnReason, 'Add error states');
      p = p.submit(p.deliverables.single, now);
      expect(p.deliverables.single.version, 2);
      p = p.accept(p.deliverables.single, now);
      expect(p.deliverables.single.acceptedVersion, 2);
      expect(acceptedCount(p), 1);
      expect(p.deliverables.single.history, hasLength(4));
      expect(p.activity, hasLength(4));
    });
  });

  test('mock plans save changes for the session', () async {
    final c = ProviderContainer.test(
      overrides: [
        networkCallsRepositoryProvider.overrideWith(
          (_) => fail('Mock contacted network'),
        ),
      ],
    );
    final sub = c.listen(projectDetailProvider('mock-portal'), (_, _) {});
    addTearDown(sub.close);
    final p = await c.read(projectDetailProvider('mock-portal').future);
    final review = p.deliverables.firstWhere(
      (d) => d.state == DeliverableState.submitted,
    );
    await c.read(projectDetailProvider('mock-portal').notifier).accept(review);
    final saved = c.read(projectDetailProvider('mock-portal')).value!;
    expect(
      saved.deliverables.firstWhere((d) => d.id == review.id).state,
      DeliverableState.accepted,
    );
    expect(saved.version, p.version + 1);
    c.invalidate(projectDetailProvider('mock-portal'));
    final again = await c.read(projectDetailProvider('mock-portal').future);
    expect(
      again.deliverables.firstWhere((d) => d.id == review.id).state,
      DeliverableState.accepted,
    );
  });

  group('live plan', () {
    test(
      'loads the project and plan, and saves without losing fields',
      () async {
        final transport = _Transport();
        final repository = LiveProjectDetailRepository(transport, me: 'u-me');
        final p = await repository.load('p1');
        expect(p.people['u-ada'], 'Ada Obi');
        expect(p.canManage, isTrue);
        expect(p.deliverables.single.state, DeliverableState.submitted);
        expect(p.tasks.single.end, DateTime(2026, 11, 4));

        await repository.save(
          p,
          p.accept(p.deliverables.single, DateTime(2026, 11, 5)),
        );
        final body = transport.sent!;
        expect(body['base_version'], 3);
        final plan = body['plan'] as Map;
        expect(plan['risks'], [
          {'id': 'r1'},
        ]);
        final d = (plan['deliverables'] as List).single as Map;
        expect(d['weight'], 3);
        expect(d['state'], 'accepted');
        expect(d['accepted_version'], 1);
        expect(d['accepted_by'], 'u-me');
        expect((plan['activity'] as List).last['text'], 'Accepted “Design” v1');
      },
    );

    test('a stale version is a conflict', () async {
      final transport = _Transport()..conflict = true;
      final repository = LiveProjectDetailRepository(transport, me: 'u-me');
      final p = await repository.load('p1');
      await expectLater(
        repository.save(
          p,
          p.accept(p.deliverables.single, DateTime(2026, 11, 5)),
        ),
        throwsA(
          isA<AccountFailure>().having(
            (f) => f.type,
            'type',
            NetworkFailureType.conflict,
          ),
        ),
      );
    });
  });

  test('the change sheets validate their text', () {
    expect(projectChangeError(reason: ' '), 'project.need_reason');
    expect(projectChangeError(name: ''), 'project.need_name');
    expect(projectChangeError(lesson: 'Book early'), isNull);
  });
}

class _Transport implements NetworkCallsRepository {
  Map<String, dynamic>? sent;
  var conflict = false;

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
    final Object body = switch (path) {
      '/project/get-project/p1/' => {
        'id': 'p1',
        'name': 'Portal',
        'health': 'at_risk',
        'owner': {'id': 'u-me', 'first_name': 'Me', 'last_name': 'Owner'},
        'alternate_owner': null,
        'members': [
          {
            'user': {'id': 'u-ada', 'first_name': 'Ada', 'last_name': 'Obi'},
          },
        ],
      },
      '/project/get-plan/p1/' => {
        'project_id': 'p1',
        'version': 3,
        'mode': 'Simple',
        'outcome': 'Launch',
        'accept_owner': 'u-me',
        'risks': [
          {'id': 'r1'},
        ],
        'deliverables': [
          {
            'id': 'd1',
            'name': 'Design',
            'owner': 'u-ada',
            'reviewer': 'u-me',
            'weight': 3,
            'state': 'submitted',
            'version': 1,
            'evidence': [],
            'history': [],
          },
        ],
        'tasks': [
          {
            'id': 't1',
            'title': 'Mockups',
            'deliverable': 'd1',
            'owner': 'u-ada',
            'start': '2026-11-02',
            'duration': 3,
            'state': 'doing',
          },
        ],
        'milestones': [],
        'activity': [],
      },
      _ => fail('Unexpected read $path'),
    };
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
    expect(path, '/project/update-plan/p1/');
    sent = data as Map<String, dynamic>;
    if (conflict) {
      return ApiResponse<T>.error(
        'stale',
        statusCode: 409,
        failureType: NetworkFailureType.conflict,
      );
    }
    final plan = Map<String, dynamic>.of(sent!['plan'] as Map<String, dynamic>)
      ..['version'] = 4;
    return ApiResponse<T>.success(plan as T);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
