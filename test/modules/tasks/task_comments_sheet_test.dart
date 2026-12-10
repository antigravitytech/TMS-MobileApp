import 'package:auto_route/auto_route.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sabi_pipu_tms/app/tms_app.dart';
import 'package:sabi_pipu_tms/modules/tasks/application/tasks_controller.dart';
import 'package:sabi_pipu_tms/modules/tasks/data/tasks_repository.dart';
import 'package:sabi_pipu_tms/modules/tasks/domain/task.dart';
import 'package:sabi_pipu_tms/router/router_config.dart';
import 'package:sabi_pipu_tms/router/tms_routes.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/english_catalog.dart';

/// Keeps comments in memory; every other tab is empty.
class _Repo implements TasksRepository {
  final comments_ = <TaskComment>[];

  @override
  Future<List<TaskComment>> comments(TaskItem task) async => [...comments_];

  @override
  Future<TaskComment> comment(
    TaskItem task,
    String body, {
    List<String> mentions = const [],
  }) async {
    final c = TaskComment(
      const TaskPerson('me', 'Ada Obi'),
      body,
      DateTime(2026, 12, 1, 9),
      mine: true,
    );
    comments_.add(c);
    return c;
  }

  @override
  Future<List<TaskActivity>> activity(TaskItem task) async => const [];

  @override
  Future<List<TaskFile>> files(TaskItem task) async => const [];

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

  Future<_Repo> open(WidgetTester tester, {bool canComment = true}) async {
    final repo = _Repo();
    final container = ProviderContainer.test(
      overrides: [tasksRepositoryProvider.overrideWithValue(repo)],
    );
    container
        .read(openedTaskProvider.notifier)
        .open(
          taskItemFromJson({
            'id': 'fixture-task',
            'reference': 'TK-12',
            'title': 'Review the rollout',
            'status': 'in_progress',
            'priority': 'medium',
            'type': 'standalone',
            'permissions': {'can_comment': canComment},
          }),
        );
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: TmsApp(assetLoader: catalog),
      ),
    );
    await tester.pump();
    await container.read(routerConfigProvider).replaceAll([
      NamedRoute(TmsRoute.task.name),
    ]);
    await tester.pumpAndSettle();
    return repo;
  }

  testWidgets('comments open in a sheet with an empty state and composer', (
    tester,
  ) async {
    final repo = await open(tester);
    // Comments are no longer a tab on the page.
    expect(find.text('Write a comment… use @ to mention'), findsNothing);

    await tester.tap(find.byTooltip('Comments'));
    await tester.pumpAndSettle();
    expect(find.text('No comments yet'), findsOneWidget);
    expect(
      find.text('Start the conversation. Use @ to mention someone.'),
      findsOneWidget,
    );

    await tester.enterText(find.byType(TextField).last, 'Looks good');
    await tester.pump();
    await tester.tap(find.byTooltip('Send comment'));
    await tester.pumpAndSettle();
    expect(repo.comments_.single.body, 'Looks good');
    expect(find.text('Looks good'), findsOneWidget);
    expect(find.text('No comments yet'), findsNothing);

    // The count badge follows the thread once the sheet closes.
    await tester.tapAt(const Offset(20, 20));
    await tester.pumpAndSettle();
    expect(find.text('1'), findsOneWidget);
  });

  testWidgets('a reader without comment access gets no composer', (
    tester,
  ) async {
    await open(tester, canComment: false);
    await tester.tap(find.byTooltip('Comments'));
    await tester.pumpAndSettle();
    expect(
      find.text('Comments on this task will show up here.'),
      findsOneWidget,
    );
    expect(find.byTooltip('Send comment'), findsNothing);
  });

  testWidgets('the Comments tab lists the thread without a composer', (
    tester,
  ) async {
    final repo = await open(tester);
    await tester.tap(find.text('Comments'));
    await tester.pumpAndSettle();
    expect(
      find.text('Tap the comment button below to add one.'),
      findsOneWidget,
    );
    expect(find.byType(TextField), findsNothing);

    await tester.tap(find.byTooltip('Comments'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'Shipping today');
    await tester.pump();
    await tester.tap(find.byTooltip('Send comment'));
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(20, 20));
    await tester.pumpAndSettle();

    expect(repo.comments_.single.body, 'Shipping today');
    expect(find.text('Shipping today'), findsOneWidget);
    expect(find.byType(TextField), findsNothing);
  });
}
