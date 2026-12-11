import 'package:auto_route/auto_route.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sabi_pipu_tms/app/tms_app.dart';
import 'package:sabi_pipu_tms/core/network/network_calls_repository.dart';
import 'package:sabi_pipu_tms/modules/projects/application/project_detail_controller.dart';
import 'package:sabi_pipu_tms/modules/projects/data/mock_project_detail_repository.dart';
import 'package:sabi_pipu_tms/modules/projects/data/project_detail_repository.dart';
import 'package:sabi_pipu_tms/modules/projects/data/projects_repository.dart';
import 'package:sabi_pipu_tms/modules/projects/domain/plan_task_rules.dart';
import 'package:sabi_pipu_tms/modules/projects/domain/project.dart';
import 'package:sabi_pipu_tms/modules/projects/domain/project_plan.dart';
import 'package:sabi_pipu_tms/router/router_config.dart';
import 'package:sabi_pipu_tms/router/tms_routes.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/english_catalog.dart';

final _today = DateUtils.dateOnly(DateTime.now());

ProjectDetail _plan({bool manage = true, DeliverableState? state}) =>
    ProjectDetail(
      id: 'p1',
      name: 'Website build',
      health: ProjectHealth.onTrack,
      me: 'u-me',
      people: const {'u-me': 'Ibrahim Musa', 'u-ada': 'Ada Obi'},
      acceptOwner: 'u-me',
      canManage: manage,
      deliverables: [
        Deliverable(
          id: 'd1',
          name: 'Sitemap',
          owner: 'u-me',
          reviewer: 'u-me',
          state: state ?? DeliverableState.inProgress,
        ),
        const Deliverable(
          id: 'd2',
          name: 'Pages',
          owner: 'u-ada',
          reviewer: 'u-me',
        ),
      ],
      tasks: [
        PlanTask(
          id: 't1',
          title: 'Kick-off call',
          deliverable: 'd1',
          owner: 'u-me',
          start: _today,
        ),
      ],
      milestones: [
        PlanMilestone(
          id: 'm1',
          name: 'Design approved',
          date: _today,
          deliverables: const ['d1'],
        ),
      ],
    );

void main() {
  group('adding work', () {
    test('managers add to any deliverable, others to their own', () {
      expect(_plan().addableFor('u-ada').map((d) => d.id), ['d1', 'd2']);
      expect(_plan(manage: false).addableFor('u-ada').map((d) => d.id), ['d2']);
    });

    test('a task starts today and reopens an accepted deliverable', () {
      final now = DateTime(2026, 12, 11, 15);
      final p = _plan(state: DeliverableState.accepted).addPlanTask(
        't2',
        title: ' Write copy ',
        deliverable: 'd1',
        owner: 'u-ada',
        now: now,
      );
      final task = p.tasks.last;
      expect(task.title, 'Write copy');
      expect(task.owner, 'u-ada');
      expect(task.start, DateTime(2026, 12, 11));
      expect(task.state, PlanTaskState.todo);
      final d1 = p.deliverables.first;
      expect(d1.state, DeliverableState.changed);
      expect(d1.version, 2);
      expect(p.activity.last.text, 'Task added: Write copy');
    });
  });

  test('a milestone is added on its day', () {
    final p = _plan().addMilestone(
      'm2',
      title: ' Site live ',
      date: DateTime(2026, 12, 25, 9),
      now: DateTime(2026, 12, 11),
    );
    expect(p.milestones.last.name, 'Site live');
    expect(p.milestones.last.date, DateTime(2026, 12, 25));
  });

  test('a plan without deliverables gets one named after it', () {
    final bare = _plan().copyWith(deliverables: const [], tasks: const []);
    expect(bare.needsDeliverableFor('u-me'), isTrue);
    final p = bare.withDeliverable('d9');
    expect(p.deliverables.single.name, 'Website build');
    expect(p.deliverables.single.owner, 'u-me');
    expect(p.needsDeliverableFor('u-me'), isFalse);
  });

  group('gig page', () {
    TestWidgetsFlutterBinding.ensureInitialized();
    late EnglishCatalog catalog;

    setUpAll(() async {
      SharedPreferences.setMockInitialValues({});
      await EasyLocalization.ensureInitialized();
      catalog = await EnglishCatalog.preload();
    });

    Future<ProviderContainer> open(
      WidgetTester tester, [
      ProjectDetail? plan,
    ]) async {
      await tester.binding.setSurfaceSize(const Size(390, 1400));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final container = ProviderContainer.test(
        overrides: [
          networkCallsRepositoryProvider.overrideWith(
            (_) => fail('Mock contacted network'),
          ),
          projectDetailRepositoryProvider.overrideWithValue(
            MockProjectDetailRepository(
              MockProjectsRepository('Ibrahim Musa'),
              me: 'u-me',
              store: {'p1': plan ?? _plan()},
            ),
          ),
        ],
      );
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: TmsApp(assetLoader: catalog),
        ),
      );
      await tester.pump();
      container.read(openedProjectProvider.notifier).open('p1', 'Website');
      await container.read(routerConfigProvider).replaceAll([
        NamedRoute(TmsRoute.project.name),
      ]);
      await tester.pumpAndSettle();
      return container;
    }

    testWidgets('Work adds a task under a deliverable for someone', (
      tester,
    ) async {
      final container = await open(tester);
      await tester.tap(find.text('Work'));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField).first, 'Write copy');
      await tester.tap(find.text('Pages'));
      await tester.tap(find.text('Ada'));
      await tester.pump();
      await tester.tap(find.byTooltip('Add task'));
      await tester.pumpAndSettle();

      final saved = container.read(projectDetailProvider('p1')).value!;
      final task = saved.tasks.last;
      expect(task.title, 'Write copy');
      expect(task.deliverable, 'd2');
      expect(task.owner, 'u-ada');
      expect(find.text('Write copy'), findsOneWidget);
    });

    testWidgets('Dates shows the month and narrows to a picked day', (
      tester,
    ) async {
      await open(tester);
      await tester.tap(find.text('Dates'));
      await tester.pumpAndSettle();

      expect(find.text(DateFormat('MMMM y').format(_today)), findsOneWidget);
      expect(find.text('Design approved'), findsOneWidget);
      expect(find.text('Kick-off call'), findsOneWidget);

      await tester.tap(find.byTooltip('Next month'));
      await tester.pumpAndSettle();
      expect(find.text('Nothing is due this month.'), findsOneWidget);

      await tester.tap(find.byTooltip('Previous month'));
      await tester.pumpAndSettle();
      await tester.tap(
        find.bySemanticsLabel(DateFormat.MMMMEEEEd().format(_today)),
      );
      await tester.pumpAndSettle();
      expect(
        find.text(DateFormat('EEEE d MMMM').format(_today)),
        findsOneWidget,
      );
      expect(find.text('Design approved'), findsOneWidget);
    });

    testWidgets('a gig with no deliverables still takes work', (tester) async {
      final container = await open(
        tester,
        _plan().copyWith(deliverables: const [], tasks: const []),
      );
      // The page's own Add task leads to Work's quick add.
      await tester.tap(find.byTooltip('Project actions'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Add task').last);
      await tester.pumpAndSettle();
      expect(find.text('Goes under Website build'), findsOneWidget);
      final field = tester.widget<EditableText>(find.byType(EditableText));
      expect(field.focusNode.hasFocus, isTrue);

      await tester.enterText(find.byType(TextField).first, 'First lesson');
      await tester.tap(find.byTooltip('Add task'));
      await tester.pumpAndSettle();
      final saved = container.read(projectDetailProvider('p1')).value!;
      expect(saved.deliverables.single.name, 'Website build');
      expect(saved.tasks.single.title, 'First lesson');
      expect(saved.tasks.single.deliverable, saved.deliverables.single.id);
    });
  });
}
