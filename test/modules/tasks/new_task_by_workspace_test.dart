import 'package:auto_route/auto_route.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sabi_pipu_tms/app/tms_app.dart';
import 'package:sabi_pipu_tms/modules/tasks/application/individual_task_extras.dart';
import 'package:sabi_pipu_tms/modules/tasks/application/tasks_controller.dart';
import 'package:sabi_pipu_tms/modules/tasks/domain/task.dart';
import 'package:sabi_pipu_tms/modules/tasks/presentation/family_task_form.dart';
import 'package:sabi_pipu_tms/modules/tasks/presentation/individual_task_form.dart';
import 'package:sabi_pipu_tms/modules/workspace/application/active_workspace_kind.dart';
import 'package:sabi_pipu_tms/modules/workspace/domain/workspace_kind.dart';
import 'package:sabi_pipu_tms/router/router_config.dart';
import 'package:sabi_pipu_tms/router/tms_routes.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/english_catalog.dart';

const _me = TaskPerson('me', 'Ibrahim Musa');
const _ada = TaskPerson('ada', 'Ada Obi');
const _tobi = TaskPerson('tobi', 'Tobi Ige');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late EnglishCatalog catalog;

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await EasyLocalization.ensureInitialized();
    catalog = await EnglishCatalog.preload();
  });

  Future<List<TaskDraft>> open(WidgetTester tester, WorkspaceKind kind) async {
    await tester.binding.setSurfaceSize(const Size(430, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final drafts = <TaskDraft>[];
    final container = ProviderContainer.test(
      overrides: [
        activeWorkspaceKindProvider.overrideWithValue(kind),
        activeWorkspaceIdProvider.overrideWithValue(null),
        taskOptionsProvider.overrideWith(
          (ref) async => const TaskOptions(me: _me, people: [_tobi, _ada]),
        ),
        createTaskProvider.overrideWithValue((draft) async {
          drafts.add(draft);
          return TaskItem(
            id: 't1',
            reference: 'TK-1',
            title: draft.title,
            type: draft.type,
            status: TaskStatus.notStarted,
            priority: draft.priority,
            assignee: draft.assignee,
            due: draft.due,
          );
        }),
      ],
    );
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: TmsApp(assetLoader: catalog),
      ),
    );
    await tester.pump();
    await container.read(routerConfigProvider).replaceAll([
      NamedRoute(TmsRoute.newTask.name),
    ]);
    await tester.pumpAndSettle();
    return drafts;
  }

  testWidgets('Family adds a kind of task for several people', (tester) async {
    final drafts = await open(tester, WorkspaceKind.family);
    expect(find.byType(FamilyTaskForm), findsOneWidget);
    expect(find.textContaining('Pick at least one person'), findsOneWidget);

    await tester.tap(find.text('Homework'));
    await tester.pumpAndSettle();
    expect(find.text("A parent checks it when it's done"), findsOneWidget);

    await tester.tap(find.text('Spelling practice'));
    await tester.tap(find.text('Ada'));
    await tester.tap(find.text('You'));
    await tester.tap(find.text('Tomorrow'));
    await tester.pumpAndSettle();
    expect(find.text('📚  Add for 2 people'), findsOneWidget);

    await tester.tap(find.text('📚  Add for 2 people'));
    await tester.pumpAndSettle();
    final draft = drafts.single;
    expect(draft.title, '📚 Spelling practice');
    expect(draft.assignees.map((p) => p.id), ['ada', 'me']);
    expect(draft.priority, TaskPriority.high);
    expect(draft.description, contains('a parent checks it'));
    expect(draft.due.difference(draft.start!).inDays, 1);
    expect(find.text('Added for Ada, You 🎉'), findsOneWidget);

    await tester.tap(find.text('Add another'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Pick at least one person'), findsOneWidget);
  });

  testWidgets('Individual tasks are your own, with invites and a client', (
    tester,
  ) async {
    final drafts = await open(tester, WorkspaceKind.individual);
    expect(find.byType(FamilyTaskForm), findsNothing);
    expect(find.text('Type'), findsNothing);
    expect(find.text('Assign to'), findsNothing);
    expect(find.byType(IndividualTaskForm), findsOneWidget);
    expect(find.text('Invite people'), findsOneWidget);
    expect(find.text('Client'), findsOneWidget);
    expect(find.text('Start and end date'), findsOneWidget);
    expect(find.text('Confidential'), findsNothing);

    await tester.enterText(find.byType(TextField).first, 'Draft the brief');
    await tester.enterText(find.byType(TextField).at(1), 'One page');
    await tester.tap(find.text('High'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Create task'));
    await tester.tap(find.text('Create task'));
    await tester.pumpAndSettle();
    final draft = drafts.single;
    final today = DateUtils.dateOnly(DateTime.now());
    expect(draft.assignee.id, 'me');
    expect(draft.type, TaskType.standalone);
    expect(draft.confidential, isFalse);
    expect(draft.priority, TaskPriority.high);
    expect(draft.description, 'One page');
    expect(draft.start, today);
    expect(draft.due, today.add(const Duration(days: 3)));
    expect(draft.imageIds, isEmpty);
  });

  test('Individual descriptions carry their pictures', () {
    const extras = IndividualTaskExtras(
      images: [
        (name: 'shot.png', url: 'https://x.test/shot.png', id: 'f1'),
        (name: 'old.png', url: 'https://x.test/old.png', id: null),
      ],
    );
    expect(
      extras.describe(' Fix the header '),
      'Fix the header\n\n![shot.png](https://x.test/shot.png)\n\n'
      '![old.png](https://x.test/old.png)',
    );
    expect(extras.describe(''), startsWith('![shot.png]'));
    expect(extras.imageIds, ['f1']);
  });

  testWidgets('Business keeps the full form', (tester) async {
    await open(tester, WorkspaceKind.business);
    expect(find.text('Type'), findsOneWidget);
    expect(find.text('Assign to'), findsOneWidget);
    expect(find.text('Invite people'), findsNothing);
  });
}
