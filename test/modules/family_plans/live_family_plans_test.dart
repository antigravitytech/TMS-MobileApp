import 'package:dio/dio.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sabi_pipu_tms/core/network/api_response.dart';
import 'package:sabi_pipu_tms/core/network/network_calls_repository.dart';
import 'package:sabi_pipu_tms/modules/authentication/domain/account.dart';
import 'package:sabi_pipu_tms/modules/family/data/family_reference.dart';
import 'package:sabi_pipu_tms/modules/family_plans/data/family_plans_repository.dart';
import 'package:sabi_pipu_tms/modules/family_plans/data/live_family_plans_repository.dart';
import 'package:sabi_pipu_tms/modules/family_plans/data/plan_recovery_store.dart';
import 'package:sabi_pipu_tms/modules/family_plans/domain/family_plan.dart';
import 'package:sabi_pipu_tms/modules/family_plans/presentation/family_plans_screen.dart';
import 'package:sabi_pipu_tms/theme/tms_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/english_catalog.dart';

void main() {
  late _Network network;
  late _Recovery recovery;
  LiveFamilyPlansRepository repository() => LiveFamilyPlansRepository(
    network,
    accountId: 'parent',
    recovery: recovery,
    workspace: AccountWorkspace.fromJson({
      'id': 'family',
      'kind': 'family',
      'name': 'Household',
      'approval_status': 'approved',
    }),
  );
  const draft = (
    title: 'Family trip',
    mode: 0,
    steps: ['Pick dates', 'Book transport', 'Pack'],
    members: [(id: 'parent', name: 'Ada'), (id: 'child', name: 'Funmi')],
  );

  setUp(() {
    network = _Network();
    recovery = _Recovery();
  });

  test(
    'resumes a restored project after a task write loses its response',
    () async {
      network.loseTaskResponse = true;
      await expectLater(
        repository().create('family', draft),
        throwsA(
          isA<AccountFailure>().having(
            (e) => e.type,
            'type',
            NetworkFailureType.timeout,
          ),
        ),
      );
      expect(network.projectWrites, 1);
      expect(network.milestones, hasLength(1));
      expect(network.tasks, hasLength(1));
      expect(network.projectBody, containsPair('alternate_owner_id', 'child'));
      expect(network.projectBody['member_ids'], ['child']);

      final restored = repository();
      final partial = await restored.load('family');
      expect(partial.members.map((p) => p.id), ['parent', 'child']);
      expect(partial.pending?.projectId, 'project');
      expect(partial.plans.single.steps.single.title, 'Pick dates');
      await restored.resume('family', partial.pending!);

      final saved = await restored.load('family');
      expect(saved.pending, isNull);
      expect(network.projectWrites, 1);
      expect(network.milestones.map((row) => row['name']), draft.steps);
      expect(network.tasks.map((row) => row['title']), draft.steps);
      expect(network.tasks.map((row) => row['assignee']['id']), [
        'parent',
        'child',
        'parent',
      ]);
      expect(network.taskWrites.map((row) => row['milestone_id']), [
        'm0',
        'm1',
        'm2',
      ]);
      expect(
        network.taskWrites.every(
          (row) =>
              row['type'] == 'project' &&
              row['project_id'] == 'project' &&
              row['due_date'] == network.projectBody['target_date'],
        ),
        isTrue,
      );
      expect(saved.plans.single.steps.map((step) => step.title), draft.steps);
    },
  );

  test('uses workflow permissions and displays server progress', () async {
    final repo = repository();
    await repo.create('family', draft);
    final plan = (await repo.load('family')).plans.single;
    final first = plan.steps.first;
    expect(first.action, PlanStepAction.submit);
    final submitted = await repo.act('family', plan, first);
    expect(submitted.status, PlanStepStatus.submitted);
    expect(submitted.action, PlanStepAction.approve);
    final approved = await repo.act('family', plan, submitted);
    expect(approved.done, isTrue);
    final refreshed = (await repo.load('family')).plans.single;
    expect(refreshed.completed, 1);
    expect(refreshed.progress, closeTo(1 / 3, .0001));
    expect(refreshed.steps.first.action, PlanStepAction.reopen);
  });

  test(
    'requires another active participant before creating the owner’s task',
    () async {
      await expectLater(
        repository().create('family', (
          title: draft.title,
          mode: draft.mode,
          steps: draft.steps,
          members: [draft.members.first],
        )),
        throwsA(isA<PlanNeedsReviewer>()),
      );
      expect(network.projectWrites, 0);
    },
  );
  testWidgets(
    'template builder returns to the plan card and can finish setup',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      network.loseTaskResponse = true;
      final container = ProviderContainer.test(
        overrides: [
          familyPlansRepositoryProvider.overrideWithValue(repository()),
        ],
      );
      late EnglishCatalog catalog;
      await tester.runAsync(() async {
        SharedPreferences.setMockInitialValues({});
        await EasyLocalization.ensureInitialized();
        catalog = await EnglishCatalog.preload();
      });
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: EasyLocalization(
            supportedLocales: const [Locale('en')],
            fallbackLocale: const Locale('en'),
            path: 'assets/translations',
            saveLocale: false,
            assetLoader: catalog,
            child: Builder(
              builder: (context) => MaterialApp(
                theme: TmsTheme.dark,
                locale: context.locale,
                supportedLocales: context.supportedLocales,
                localizationsDelegates: context.localizationDelegates,
                home: FamilyPlansScreen(workspace: familyReference()),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Family trip'));
      await tester.pumpAndSettle();
      expect(find.text('New family plan'), findsOneWidget);
      expect(find.text('Funmi'), findsOneWidget);
      await tester.tap(find.text('Create plan'));
      await tester.pumpAndSettle();
      expect(find.text('New family plan'), findsNothing);
      expect(find.text('Pick dates and destination'), findsOneWidget);

      await tester.tap(find.text('Finish setting up steps'));
      await tester.pumpAndSettle();
      expect(find.text('Finish setting up steps'), findsNothing);
      expect(network.projectWrites, 1);
      expect(network.tasks, hasLength(9));
      expect(tester.takeException(), isNull);
    },
  );
}

typedef _Json = Map<String, dynamic>;

class _Recovery implements PlanRecoveryStore {
  PendingPlan? pending;
  @override
  Future<PendingPlan?> load() async => pending;
  @override
  Future<void> save(PendingPlan pending) async => this.pending = pending;
  @override
  Future<void> clear() async => pending = null;
}

class _Network implements NetworkCallsRepository {
  int projectWrites = 0;
  bool loseTaskResponse = false;
  _Json projectBody = {};
  final milestones = <_Json>[];
  final tasks = <_Json>[];
  final taskWrites = <_Json>[];

  final people = <String, _Json>{
    'parent': {'id': 'parent', 'first_name': 'Ada'},
    'child': {'id': 'child', 'first_name': 'Funmi'},
  };

  Map<String, Object> _page(List<_Json> rows) => {
    'items': rows,
    'total_pages': 1,
  };

  @override
  Future<ApiResponse<T>> get<T>(
    String path, {
    Object? data,
    Map<String, dynamic>? queryParameters,
    bool withToken = true,
    CancelToken? cancelToken,
    bool logResponse = false,
    ProgressCallback? onReceiveProgress,
  }) async {
    final completed = tasks
        .where((task) => task['status'] == 'completed')
        .length;
    final body = switch (path) {
      '/workspace/list-members/family/' => _page([
        for (final user in people.values) {'user': user, 'status': 'active'},
        {
          'user': {'id': 'suspended'},
          'status': 'suspended',
        },
      ]),
      '/project/list-projects/family/' => _page([
        if (projectWrites > 0) {'id': 'project'},
      ]),
      '/project/get-project/project/' => {
        'id': 'project',
        'name': 'Family trip',
        'milestones': milestones.reversed.toList(),
        'stats': {
          'completed_tasks': completed,
          'total_tasks': tasks.length,
          'progress': tasks.isEmpty ? 0 : 100 * completed / tasks.length,
        },
      },
      '/task/list-tasks/family/' => _page(tasks.reversed.toList()),
      _ => throw StateError('Unexpected request $path'),
    };
    return ApiResponse.success(body as T);
  }

  @override
  Future<ApiResponse<T>> post<T>(
    String path, {
    Object? data,
    Map<String, dynamic>? queryParameters,
    bool withToken = true,
    CancelToken? cancelToken,
    bool logResponse = false,
    ProgressCallback? onSendProgress,
    ProgressCallback? onReceiveProgress,
    ResponseType? responseType,
  }) async {
    final body = data as _Json;
    switch (path) {
      case '/project/create-project/family/':
        projectWrites++;
        projectBody = body;
        return ApiResponse.success(
          {'id': 'project', 'target_date': body['target_date']} as T,
        );
      case '/project/create-milestone/project/':
        final row = <String, dynamic>{...body, 'id': 'm${milestones.length}'};
        milestones.add(row);
        return ApiResponse.success(row as T);
      case '/task/create-task/family/':
        taskWrites.add(body);
        final ids = body['assignee_ids'] as List;
        final row = <String, dynamic>{
          'id': 't${tasks.length}',
          'title': body['title'],
          'assignee': people[ids.single],
          'project': {'id': body['project_id']},
          'milestone': {'id': body['milestone_id']},
          'status': 'in_progress',
          'permissions': {'can_submit': true},
        };
        tasks.add(row);
        if (loseTaskResponse) {
          loseTaskResponse = false;
          return ApiResponse.error(
            'timeout',
            failureType: NetworkFailureType.timeout,
          );
        }
        return ApiResponse.success([row] as T);
      case '/task/submit-task/t0/':
        expect(body, {'note': ''});
        tasks.first['status'] = 'submitted';
        tasks.first['permissions'] = {'can_approve': true};
        return ApiResponse.success(tasks.first as T);
      case '/task/approve-task/t0/':
        expect(body, {'comment': ''});
        tasks.first['status'] = 'completed';
        tasks.first['permissions'] = {'can_edit': true};
        return ApiResponse.success(tasks.first as T);
      default:
        throw StateError('Unexpected request $path');
    }
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
