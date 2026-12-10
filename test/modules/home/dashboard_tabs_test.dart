import 'dart:async';

import 'package:auto_route/auto_route.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sabi_pipu_tms/app/tms_app.dart';
import 'package:sabi_pipu_tms/core/network/api_response.dart';
import 'package:sabi_pipu_tms/modules/authentication/domain/account.dart';
import 'package:sabi_pipu_tms/modules/tasks/application/tasks_controller.dart';
import 'package:sabi_pipu_tms/modules/tasks/data/tasks_repository.dart';
import 'package:sabi_pipu_tms/modules/tasks/domain/task.dart';
import 'package:sabi_pipu_tms/modules/tasks/presentation/tasks_screen.dart';
import 'package:sabi_pipu_tms/modules/workspace/application/workspace_preview.dart';
import 'package:sabi_pipu_tms/router/router_config.dart';
import 'package:sabi_pipu_tms/router/tms_routes.dart';
import 'package:sabi_pipu_tms/shared/design/design_widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/english_catalog.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late EnglishCatalog catalog;
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await EasyLocalization.ensureInitialized();
    catalog = await EnglishCatalog.preload();
  });

  testWidgets(
    'dashboard tabs load lazily and refresh with their state intact',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      late _DeferredTasks repository;
      final container = ProviderContainer(
        overrides: [
          tasksRepositoryProvider.overrideWith(
            (ref) =>
                repository = _DeferredTasks(ref.read(workspacePreviewProvider)),
          ),
        ],
      );
      addTearDown(container.dispose);
      container.read(tasksRepositoryProvider);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: TmsApp(assetLoader: catalog),
        ),
      );
      await tester.pump();
      final router = container.read(routerConfigProvider);
      await router.replaceAll([NamedRoute(TmsRoute.home.name)]);
      await tester.pumpAndSettle();
      expect(repository.loads, isEmpty);

      Future<void> select(String label) async {
        await tester.tap(
          find.descendant(
            of: find.byType(DesignTabs),
            matching: find.text(label),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 650));
      }

      await select('My tasks');
      expect(router.currentPath, TmsRoute.tasks.path);
      expect(repository.loads, hasLength(1));
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      repository.loads[0].$2.complete(_tasks('Cached task'));
      final provider = tasksListProvider(TaskScope.mine);
      await tester.pumpAndSettle();
      final nextPage = container.read(provider.notifier).loadMore();
      expect(repository.loads[1].$1, 2);
      repository.loads[1].$2.complete(_secondPage);
      await nextPage;
      await tester.pumpAndSettle();
      await tester.tap(find.text('In progress').first);
      await tester.pumpAndSettle();
      expect(find.text('Cached task'), findsOneWidget);
      expect(find.text('Completed task'), findsNothing);
      final tasksState = tester.state(find.byType(TasksScreen));
      final scrollable = find.byType(Scrollable).first;
      final position = tester.state<ScrollableState>(scrollable).position;
      position.jumpTo(60);
      await tester.pumpAndSettle();

      await select('Home');
      expect(router.topRoute.name, TmsRoute.home.name);
      await select('My tasks');
      expect(repository.loads, hasLength(3));
      expect(repository.loads[2].$1, 1);
      expect(tester.state(find.byType(TasksScreen)), same(tasksState));
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.text('Cached task'), findsOneWidget);
      expect(find.text('Completed task'), findsNothing);

      expect(tester.state<ScrollableState>(scrollable).position.pixels, 60);
      expect(container.read(provider).requireValue.page, 2);

      repository.loads[2].$2.complete(_tasks('Refreshed task'));
      await tester.pump();
      expect(repository.loads[3].$1, 2);
      expect(find.text('Cached task'), findsOneWidget);
      repository.loads[3].$2.complete(_secondPage);
      await tester.pumpAndSettle();
      expect(find.text('Refreshed task'), findsOneWidget);
      expect(tester.state<ScrollableState>(scrollable).position.pixels, 60);
      expect(container.read(provider).requireValue.page, 2);
      expect(find.text('Cached task'), findsNothing);
      expect(find.text('Completed task'), findsNothing);

      await select('Home');
      await select('My tasks');
      repository.loads[4].$2.completeError(
        const AccountFailure(NetworkFailureType.server),
      );
      await tester.pumpAndSettle();
      expect(find.text('Refreshed task'), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(container.read(provider).requireValue.page, 2);
    },
  );
}

class _DeferredTasks extends MockTasksRepository {
  _DeferredTasks(super.preview);

  final loads = <(int, Completer<TaskList>)>[];

  @override
  Future<TaskList> list(TaskScope scope, {int page = 1}) {
    final load = Completer<TaskList>();
    loads.add((page, load));
    return load.future;
  }
}

TaskList _tasks(String title) => TaskList(
  [
    _task('first', title),
    for (var i = 1; i <= 12; i++) _task('extra-$i', 'Extra task $i'),
    const TaskItem(
      id: 'completed',
      reference: 'TK-2',
      title: 'Completed task',
      status: TaskStatus.completed,
      priority: TaskPriority.medium,
      type: TaskType.standalone,
    ),
  ],
  {},
  hasMore: true,
);

final _secondPage = TaskList([_task('second', 'Page two task')], {}, page: 2);

TaskItem _task(String id, String title) => TaskItem(
  id: id,
  reference: 'TK-$id',
  title: title,
  status: TaskStatus.inProgress,
  priority: TaskPriority.medium,
  type: TaskType.standalone,
);
