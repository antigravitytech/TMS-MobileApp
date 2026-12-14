import 'package:auto_route/auto_route.dart';
import 'package:dio/dio.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sabi_pipu_tms/app/tms_app.dart';
import 'package:sabi_pipu_tms/core/network/api_response.dart';
import 'package:sabi_pipu_tms/core/network/network_calls_repository.dart';
import 'package:sabi_pipu_tms/modules/tasks/application/tasks_controller.dart';
import 'package:sabi_pipu_tms/modules/tasks/data/tasks_repository.dart';
import 'package:sabi_pipu_tms/modules/tasks/domain/task.dart';
import 'package:sabi_pipu_tms/router/router_config.dart';
import 'package:sabi_pipu_tms/router/tms_routes.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/english_catalog.dart';

typedef _Json = Map<String, dynamic>;

_Json _taskJson({
  String title = 'Review the rollout',
  String status = 'in_progress',
}) => {
  'id': 'task-1',
  'reference': 'TK-12',
  'title': title,
  'status': status,
  'priority': 'medium',
  'type': 'standalone',
  'assignee': {'id': 'u-ada', 'first_name': 'Ada'},
  'assigner': {'id': 'me', 'first_name': 'Dana'},
  'permissions': {
    'can_edit': true,
    'can_delete': true,
    'can_change_due_date': true,
    'can_close': true,
    'can_toggle_checklist': true,
  },
};

/// Records every write and answers with task, checklist or message JSON.
class _Transport implements NetworkCallsRepository {
  final writes = <(String, String, Object?)>[];
  var title = 'Review the rollout';

  ApiResponse<T> _ok<T>(Object body) => ApiResponse<T>.success(body as T);

  Object _reply(String method, String path, Object? data) {
    writes.add((method, path, data));
    if (path.startsWith('/task/get-task/')) {
      return {
        ..._taskJson(title: title),
        'checklist': [
          {'id': 'c2', 'text': 'Write tests', 'is_done': false, 'position': 1},
          {'id': 'c1', 'text': 'Draft plan', 'is_done': true, 'position': 0},
        ],
        'watchers': [
          {'id': 'u-jo', 'first_name': 'Jo', 'last_name': 'Obi'},
        ],
      };
    }
    if (path.startsWith('/task/add-checklist-item/')) {
      final body = data! as _Json;
      return {'id': 'c3', ...body, 'is_done': false};
    }
    if (path.startsWith('/task/update-task/')) {
      title = (data! as _Json)['title'] as String? ?? title;
      return _taskJson(title: title);
    }
    if (path.startsWith('/task/close-task/')) {
      return _taskJson(status: 'closed');
    }
    if (path.startsWith('/task/reopen-task/') ||
        path.startsWith('/task/change-due-date/')) {
      return _taskJson();
    }
    if (path.startsWith('/task/duplicate-task/')) {
      return {..._taskJson(), 'id': 'task-2', 'reference': 'TK-13'};
    }
    if (path.startsWith('/task/list-')) {
      return {'items': <Object>[], 'total_pages': 1};
    }
    if (path.startsWith('/task/get-summary/')) return {'tabs': <String, int>{}};
    return {'message': 'ok'};
  }

  @override
  Future<ApiResponse<T>> get<T>(
    String path, {
    Object? data,
    Map<String, dynamic>? queryParameters,
    bool withToken = true,
    CancelToken? cancelToken,
    bool logResponse = false,
    ProgressCallback? onReceiveProgress,
  }) async => _ok(_reply('GET', path, queryParameters));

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
  }) async => _ok(_reply('POST', path, data));

  @override
  Future<ApiResponse<T>> put<T>(
    String path, {
    Object? data,
    Map<String, dynamic>? queryParameters,
    bool withToken = true,
    CancelToken? cancelToken,
    bool logResponse = false,
    ProgressCallback? onSendProgress,
    ProgressCallback? onReceiveProgress,
  }) async => _ok(_reply('PUT', path, data));

  @override
  Future<ApiResponse<T>> delete<T>(
    String path, {
    Object? data,
    Map<String, dynamic>? queryParameters,
    bool withToken = true,
    CancelToken? cancelToken,
    bool logResponse = false,
  }) async => _ok(_reply('DELETE', path, data));

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late EnglishCatalog catalog;
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await EasyLocalization.ensureInitialized();
    catalog = await EnglishCatalog.preload();
  });

  test('the live edits send the web drawer\'s requests', () async {
    final transport = _Transport();
    final edits = LiveTaskEditsRepository(LiveTasksRepository(transport));
    final task = taskItemFromJson(_taskJson());

    final detail = await edits.detail(task);
    expect(detail.checklist.map((c) => c.text), ['Draft plan', 'Write tests']);
    expect(detail.checked, 1);
    expect(detail.watchers.single.name, 'Jo Obi');
    expect(task.permissions.canClose, isTrue);

    await edits.update(task, title: ' New name ', description: '  ');
    await edits.setVisibility(task, confidential: true, viewers: ['u-jo']);
    await edits.changeDue(task, DateTime(2090, 3, 4), ' Vendor late ');
    final closed = await edits.close(task, '   ');
    expect(closed.status, TaskStatus.closed);
    await edits.reopen(task, 'Fix didn’t hold');
    final copy = await edits.duplicate(task);
    expect(copy.reference, 'TK-13');
    await edits.delete(task);
    final item = await edits.addChecklistItem(task, ' Ship it ', 2);
    expect((item.id, item.text, item.position), ('c3', 'Ship it', 2));
    await edits.setChecklistItem(task, item.toggled());
    await edits.deleteChecklistItem(task, item);
    final comment = TaskComment(TaskPerson('u', 'U'), 'Hi', _at, id: 'k1');
    await edits.toggleLike(task, comment);
    await edits.deleteComment(task, comment);
    await edits.deleteFile(task, const TaskFile('a.pdf', 10, id: 'f1'));
    await edits.requestAccess('task-9');

    final writes = [
      for (final w in transport.writes)
        if (w.$1 != 'GET') (w.$1, w.$2),
    ];
    expect(writes, [
      ('PUT', '/task/update-task/task-1/'),
      ('PUT', '/task/update-task/task-1/'),
      ('POST', '/task/change-due-date/task-1/'),
      ('POST', '/task/close-task/task-1/'),
      ('POST', '/task/reopen-task/task-1/'),
      ('POST', '/task/duplicate-task/task-1/'),
      ('DELETE', '/task/delete-task/task-1/'),
      ('POST', '/task/add-checklist-item/task-1/'),
      ('PUT', '/task/update-checklist-item/task-1/c3/'),
      ('DELETE', '/task/delete-checklist-item/task-1/c3/'),
      ('POST', '/task/toggle-comment-like/task-1/k1/'),
      ('DELETE', '/task/delete-comment/task-1/k1/'),
      ('DELETE', '/task/delete-attachment/task-1/f1/'),
      ('POST', '/task/request-access/task-9/'),
    ]);
    Object? body(String path) =>
        transport.writes.firstWhere((w) => w.$2.startsWith(path)).$3;
    expect(body('/task/update-task/'), {
      'title': 'New name',
      'description': null,
    });
    expect(transport.writes.where((w) => w.$1 == 'PUT').elementAt(1).$3, {
      'visibility': 'confidential',
      'visible_to': ['u-jo'],
    });
    expect(body('/task/change-due-date/'), {
      'due_date': '2090-03-04',
      'reason': 'Vendor late',
    });
    expect(body('/task/close-task/'), {'reason': null});
    expect(body('/task/reopen-task/'), {'reason': 'Fix didn’t hold'});
    expect(body('/task/update-checklist-item/'), {
      'text': 'Ship it',
      'is_done': true,
      'position': 2,
    });
  });

  testWidgets('the task menu edits, ticks the checklist and deletes', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(430, 1600));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final transport = _Transport();
    final container = ProviderContainer.test(
      overrides: [
        tasksRepositoryProvider.overrideWithValue(
          LiveTasksRepository(transport),
        ),
      ],
    );
    container
        .read(openedTaskProvider.notifier)
        .open(taskItemFromJson(_taskJson()));
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: TmsApp(assetLoader: catalog),
      ),
    );
    await tester.pump();
    final router = container.read(routerConfigProvider);
    await router.replaceAll([
      NamedRoute(TmsRoute.tasks.name),
      NamedRoute(TmsRoute.task.name),
    ]);
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Task actions'));
    await tester.pumpAndSettle();
    for (final label in [
      'Edit details',
      'Who can see this',
      'Change target date',
      'Duplicate',
      'Close task',
      'Delete task',
    ]) {
      expect(find.text(label), findsOneWidget);
    }
    await tester.tap(find.text('Edit details'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'Ship the rollout');
    await tester.tap(find.text('Save changes'));
    await tester.pumpAndSettle();
    expect(find.text('Task updated'), findsOneWidget);
    expect(find.text('Ship the rollout'), findsOneWidget);

    await tester.tap(find.text('Details'));
    await tester.pumpAndSettle();
    expect(find.text('1 of 2 done'), findsOneWidget);
    expect(find.text('Watching: Jo'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('Mark “Write tests” done'));
    await tester.pumpAndSettle();
    expect(find.text('2 of 2 done'), findsOneWidget);
    final tick = transport.writes.last;
    expect(tick.$2, '/task/update-checklist-item/task-1/c2/');
    expect(tick.$3, {'text': 'Write tests', 'is_done': true, 'position': 1});

    await tester.tap(find.byTooltip('Task actions'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete task'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete task').last);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text('Task deleted'), findsWidgets);
    await tester.pumpAndSettle();
    expect(transport.writes.last.$2, '/task/delete-task/task-1/');
    expect(find.text('Ship the rollout'), findsNothing);
  });
}

final _at = DateTime(2090);
