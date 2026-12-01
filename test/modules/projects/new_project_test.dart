import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sabi_pipu_tms/core/config/environment.dart';
import 'package:sabi_pipu_tms/core/network/api_response.dart';
import 'package:sabi_pipu_tms/core/network/network_calls_repository.dart';
import 'package:sabi_pipu_tms/modules/authentication/domain/account.dart';
import 'package:sabi_pipu_tms/modules/home/application/live_home.dart';
import 'package:sabi_pipu_tms/modules/projects/application/new_project_controller.dart';
import 'package:sabi_pipu_tms/modules/projects/application/new_project_editing.dart';
import 'package:sabi_pipu_tms/modules/projects/application/project_detail_controller.dart';
import 'package:sabi_pipu_tms/modules/projects/data/projects_repository.dart';
import 'package:sabi_pipu_tms/modules/projects/domain/project.dart';
import 'package:sabi_pipu_tms/modules/projects/domain/project_templates.dart';
import 'package:sabi_pipu_tms/modules/projects/domain/project_wizard.dart';
import 'package:sabi_pipu_tms/modules/workspace/domain/workspace_kind.dart';

void main() {
  var n = 0;
  String id(String prefix) => '$prefix${n++}';

  test('each workspace kind gets the web app\'s templates', () {
    expect(templatesFor(WorkspaceKind.business).map((t) => t.key), [
      'outreach',
      'onboarding',
      'website',
      'release',
      'rollout',
    ]);
    expect(templatesFor(WorkspaceKind.family), hasLength(5));
    expect(templatesFor(WorkspaceKind.individual), hasLength(10));
    expect(templatesFor(WorkspaceKind.church), hasLength(8));
  });

  test('a plan chains tasks on working days and dates milestones', () {
    final brand = gigTemplates.firstWhere((t) => t.key == 'brand');
    // Monday 7 December 2026.
    final built = buildPlan(
      brand,
      PlanInputs(owner: 'me', accept: 'sam', start: DateTime(2026, 12, 7)),
      newId: id,
      now: DateTime(2026, 12, 1),
    );
    final tasks = (built.plan['tasks'] as List).cast<Map<String, dynamic>>();
    expect(tasks.map((t) => t['start']).take(4), [
      '2026-12-07', // Discovery call, 1 day
      '2026-12-08', // Write the brief, after it
      '2026-12-09', // Moodboard, once the brief is done
      '2026-12-10', // Three logo concepts, 3 days
    ]);
    expect(tasks[2]['deps'], [
      {'id': tasks[1]['id'], 'type': 'FS', 'lag': 0},
    ]);
    // Concepts run 10–14 Dec over the weekend; the final pack follows.
    expect(tasks[4]['start'], '2026-12-15');
    expect(built.milestones.map((m) => m.name), ['Concepts', 'Handover']);
    expect(built.finish, DateTime(2026, 12, 21));
    expect(built.plan['automations'], {'AUTO-01': true, 'AUTO-02': true});
    expect((built.plan['risks'] as List).single['owner'], 'me');
    final deliverables = (built.plan['deliverables'] as List).cast<Map>();
    expect(deliverables.first['reviewer'], 'sam');
    expect(built.lateBy(DateTime(2026, 12, 17)), 2);

    final due = buildPlan(
      brand,
      PlanInputs(
        owner: 'me',
        accept: 'me',
        start: DateTime(2026, 12, 7),
        due: DateTime(2026, 12, 31),
      ),
      newId: id,
    );
    expect((due.plan['milestones'] as List).last['date'], '2026-12-31');
  });

  test('a customised template is checked before going on', () {
    expect(templateIssues(blankTemplate).map((i) => i.key), [
      'unnamed_deliverable',
      'unnamed_task',
    ]);
    final advanced = businessTemplates.firstWhere((t) => t.mode == 'Advanced');
    expect(advanced.withMode('Simple').automations, [
      for (final a in advanced.automations)
        if (automationAllowed(a, 'Simple')) a,
    ]);
  });

  test('the preview wizard creates a project with its plan', () async {
    final c = ProviderContainer.test(
      overrides: [
        networkCallsRepositoryProvider.overrideWith(
          (_) => fail('The preview contacted the network'),
        ),
      ],
    );
    final sub = c.listen(newProjectProvider, (_, _) {});
    addTearDown(sub.close);
    final wizard = c.read(newProjectProvider.notifier);
    expect(wizard.next(), NewProjectIssue.nameTooShort);
    wizard.setName('Shop opening');
    expect(wizard.next(), isNull);
    expect(wizard.next(), NewProjectIssue.pickTemplate);
    wizard.pick(blankTemplate);
    expect(wizard.next(), isNull);
    expect(wizard.next(), NewProjectIssue.fixTemplate);
    final key = c.read(newProjectProvider).template!.deliverables.single.key;
    wizard
      ..updateDeliverable(key, (d) => d.copyWith(name: 'Shop ready'))
      ..updateTask(key, 0, (t) => t.copyWith(title: 'Paint the walls'));
    expect(c.read(newProjectProvider).customised, isTrue);
    expect(wizard.next(), isNull);
    expect(wizard.next(), isNull);
    expect(c.read(newProjectProvider).step, NewProjectStep.preview);
    final project = await wizard.publish(draft: false, templateName: '');
    expect(project!.name, 'Shop opening');
    final detail = await c.read(projectDetailProvider(project.id).future);
    expect(detail.deliverables.single.name, 'Shop ready');
    expect(detail.tasks.single.title, 'Paint the walls');
    final list = await c.read(projectsRepositoryProvider).list();
    expect(list.map((p) => p.name), contains('Shop opening'));
  });

  test('live creation sends the project, then its first plan', () async {
    final transport = _Transport();
    final c = ProviderContainer.test(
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
    final project = await c
        .read(projectsRepositoryProvider)
        .createWithPlan(
          NewProjectRequest(
            name: ' Rebrand ',
            description: 'New look',
            ownerId: 'u1',
            memberIds: const ['u2'],
            start: DateTime(2026, 12, 7),
            target: DateTime(2026, 12, 21),
            plan: const {'mode': 'Simple', 'tasks': []},
            draft: true,
          ),
        );
    expect(project.id, 'p9');
    final (path, body) = transport.posts.single;
    expect(path, '/project/create-project/ws/');
    expect(body, containsPair('name', 'Rebrand'));
    expect(body, containsPair('owner_id', 'u1'));
    expect(body, containsPair('member_ids', ['u2']));
    expect(body, containsPair('start_date', '2026-12-07'));
    expect(body, containsPair('target_date', '2026-12-21'));
    expect(body, containsPair('approval_policy', 'pm_alt'));
    expect(transport.planSave?.$1, '/project/update-plan/p9/');
    expect(transport.planSave?.$2, {
      'base_version': 1,
      'plan': {
        'mode': 'Simple',
        'tasks': [],
        'project_id': 'p9',
        'draft': true,
      },
    });
  });
}

class _Transport implements NetworkCallsRepository {
  final posts = <(String, Map<String, dynamic>)>[];
  (String, Object?)? planSave;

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
    posts.add((path, data! as Map<String, dynamic>));
    return ApiResponse<T>.success(
      <String, dynamic>{
            'id': 'p9',
            'name': 'Rebrand',
            'health': 'on_track',
            'owner': {'first_name': 'Ari', 'last_name': 'Lee'},
          }
          as T,
    );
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
    planSave = (path, data);
    return ApiResponse<T>.success(<String, dynamic>{'version': 2} as T);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
