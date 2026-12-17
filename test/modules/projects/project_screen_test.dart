import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sabi_pipu_tms/modules/projects/domain/project_plan.dart';
import 'package:sabi_pipu_tms/modules/projects/presentation/widgets/project_tabs.dart';
import 'package:sabi_pipu_tms/shared/design/design_widgets.dart';
import 'package:sabi_pipu_tms/shared/kit/kit.dart';
import 'package:sabi_pipu_tms/shared/widgets/tms_chip.dart';

import 'project_app.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(ProjectApp.prepare);

  const tabNames = {
    ProjectTab.work: 'Tasks',
    ProjectTab.overview: 'Overview',
    ProjectTab.plan: 'Plan',
    ProjectTab.people: 'People',
    ProjectTab.money: 'Money',
    ProjectTab.dates: 'Dates',
    ProjectTab.files: 'Files',
    ProjectTab.reports: 'Reports',
    ProjectTab.command: 'Command centre',
    ProjectTab.commercials: 'Commercials',
    ProjectTab.governance: 'Governance',
    ProjectTab.analytics: 'Analytics',
  };

  for (final (id, mode) in [
    ('mock-portal', 'Simple'),
    ('mock-app', 'Simple'),
    ('mock-hiring', 'Intermediate'),
    ('mock-pos', 'Advanced'),
  ]) {
    testWidgets('$id shows every $mode tab', (tester) async {
      final app = await ProjectApp.project(tester, id);
      expect(app.detail(id).plan.mode, mode);
      for (final tab in modeTabs(mode)) {
        await app.tap(find.widgetWithText(TmsChip, tabNames[tab]!).first);
        await app.settle('$id ${tab.name}');
      }
      for (final item in ['Automations', 'Close project']) {
        await app.tap(find.byTooltip('Project actions'));
        await app.tapText(item);
        await app.settle('$id $item');
      }
      await app.finish();
    });
  }

  testWidgets('every task and deliverable opens', (tester) async {
    for (final id in ['mock-portal', 'mock-hiring', 'mock-pos']) {
      final app = await ProjectApp.project(tester, id);
      final p = app.detail(id);
      for (final t in [p.plan.tasks.first, p.plan.tasks.last]) {
        await app.tap(find.text(t.title).first);
        await app.settle('$id ${t.title}');
        await tester.tapAt(const Offset(180, 10));
        await app.settle();
      }
      await app.finish();
    }
  });

  testWidgets('a new task joins the plan and can be ticked off', (
    tester,
  ) async {
    const id = 'mock-app';
    final app = await ProjectApp.project(tester, id);
    final before = app.detail(id).plan.tasks.length;
    await tester.enterText(find.byType(EditableText).last, 'Call the printer');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await app.settle();
    final tasks = app.detail(id).plan.tasks;
    expect(tasks, hasLength(before + 1));
    expect(tasks.last.title, 'Call the printer');
    expect(find.text('Call the printer'), findsWidgets);
    expect(tasks.last.state, PlanTaskState.todo);
    await app.finish();
  });

  testWidgets('changing the level keeps the work', (tester) async {
    const id = 'mock-app';
    final app = await ProjectApp.project(tester, id);
    final tasks = app.detail(id).plan.tasks.length;
    await app.tap(find.byTooltip('Project actions'));
    await app.tapText('Change level of detail');
    await app.tapText('Advanced');
    await app.tapText('Switch to Advanced');
    expect(app.detail(id).plan.mode, 'Advanced');
    expect(app.detail(id).plan.tasks, hasLength(tasks));
    expect(find.widgetWithText(TmsChip, 'Governance'), findsOneWidget);
    await app.finish();
  });

  testWidgets('someone from the workspace joins the project', (tester) async {
    const id = 'mock-app';
    final app = await ProjectApp.project(tester, id);
    await app.tap(find.widgetWithText(TmsChip, 'People').first);
    await app.tapText('Add people');
    await app.tapText('Pick members');
    await app.tapText('Ngozi Adeyemi');
    await app.tapText('Done');
    await app.tapText('Add 1 person');
    expect(
      app.detail(id).info.members.map((m) => m.userId),
      contains('Ngozi Adeyemi'),
    );
    expect(find.text('Ngozi Adeyemi'), findsWidgets);
    await app.finish();
  });

  testWidgets('submitted work is accepted or returned with a reason', (
    tester,
  ) async {
    const id = 'mock-portal';
    final app = await ProjectApp.project(tester, id, deliverable: 'd1');
    expect(find.text('Who confirms the work?'), findsOneWidget);
    await app.tapText('Accept v1');
    Deliverable d(String d) => app.detail(id).plan.deliverable(d)!;
    expect(d('d1').state, DeliverableState.accepted);
    await app.finish();

    final again = await ProjectApp.project(tester, id, deliverable: 'd2');
    await again.tapText('Return');
    // A reason is needed first.
    await again.tapText('Return');
    expect(
      again.detail(id).plan.deliverable('d2')!.state,
      DeliverableState.submitted,
    );
    await tester.enterText(find.byType(EditableText).last, 'Retries fail');
    await again.settle();
    await again.tapText('Return');
    final returned = again.detail(id).plan.deliverable('d2')!;
    expect(returned.state, DeliverableState.returned);
    expect(returned.returnReason, 'Retries fail');
    await again.finish();
  });

  for (final (id, mode) in [
    ('mock-portal', 'Simple'),
    ('mock-hiring', 'Intermediate'),
    ('mock-pos', 'Advanced'),
  ]) {
    testWidgets('every button on $id answers', (tester) async {
      final app = await ProjectApp.project(tester, id);
      final buttons = find.byWidgetPredicate(
        (w) => w is DesignButton || w is KitMiniButton,
      );
      for (final tab in modeTabs(mode)) {
        final chip = find.widgetWithText(TmsChip, tabNames[tab]!);
        for (var i = 0; ; i++) {
          await app.tap(chip.first);
          if (i >= buttons.evaluate().length) break;
          final button = buttons.at(i);
          final label = switch (tester.widget(button)) {
            final DesignButton b => b.label,
            final KitMiniButton b => b.label,
            _ => '',
          };
          await tester.ensureVisible(button);
          await tester.tap(button, warnIfMissed: false);
          await app.settle('$id ${tab.name}: $label');
          await app.closeSheets(chip);
        }
      }
      await app.finish();
    });
  }
}
