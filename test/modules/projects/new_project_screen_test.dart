import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sabi_pipu_tms/modules/projects/application/new_project_controller.dart';
import 'package:sabi_pipu_tms/modules/projects/application/projects_controller.dart';
import 'package:sabi_pipu_tms/router/tms_routes.dart';

import 'project_app.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(ProjectApp.prepare);

  testWidgets('the wizard makes a project from a template', (tester) async {
    final app = await ProjectApp.open(tester, TmsRoute.newProject);
    await app.tapText('Next');
    expect(find.text('Give the project a name'), findsWidgets);
    await app.type('Project name', 'Ikeja office');
    await app.tapText('Next');
    await app.tapText('Advanced');
    await app.tapText('Next');
    await app.tapText('Next');
    await app.tapText('Client website');
    await app.tapText('Next');
    expect(find.text('Check it over'), findsOneWidget);
    await app.tapText('Create project');
    final launched = app.container.read(newProjectProvider).launched!;
    expect(launched.project.name, 'Ikeja office');
    expect(launched.tasks, greaterThan(0));
    await app.tapText('Open project');
    final p = app.detail(launched.project.id);
    expect(p.plan.mode, 'Advanced');
    expect(p.plan.draft, isFalse);
    expect(p.plan.tasks, hasLength(launched.tasks));
    await app.finish();
  });

  testWidgets('leaving the wizard keeps a draft to continue', (tester) async {
    final app = await ProjectApp.open(tester, TmsRoute.newProject);
    await app.type('Project name', 'Half done');
    await app.tapText('Next');
    await app.finish();
    await tester.binding.handlePopRoute();
    await app.settle();
    expect(find.text('1 draft'), findsOneWidget);
    await app.tapText('Continue');
    expect(app.container.read(newProjectProvider).draft.name, 'Half done');
    expect(find.text('How much detail do you need?'), findsOneWidget);
    await app.tap(find.byTooltip('Delete draft'));
    await app.tapText('Delete draft');
    expect(find.text('1 draft'), findsNothing);
    await app.finish();
  });

  testWidgets('a pasted list becomes the work plan', (tester) async {
    final app = await ProjectApp.open(tester, TmsRoute.newProject);
    await app.type('Project name', 'Party');
    for (var i = 0; i < 3; i++) {
      await app.tapText('Next');
    }
    await app.tapText('Type or paste a list');
    await tester.enterText(
      find.byType(EditableText).last,
      'Venue:\nVisit three venues 2 days\nFood:\nAgree the menu',
    );
    await app.settle();
    await app.tapText('Make my work plan');
    final plan = app.container.read(newProjectProvider).draft.plan!;
    expect([for (final d in plan.deliverables) d.name], ['Venue', 'Food']);
    await app.tapText('Next');
    expect(find.text('Check it over'), findsOneWidget);
    await app.finish();
  });

  testWidgets('the list searches, filters, sorts and opens', (tester) async {
    final app = await ProjectApp.open(tester, TmsRoute.projects);
    expect(find.text('Customer Portal Revamp'), findsWidgets);
    await app.tapText('All');
    expect(app.container.read(projectListViewProvider).filter.mine, isFalse);
    expect(find.text('POS rollout — Lagos, Abuja, Kano'), findsWidgets);
    await tester.enterText(find.byType(EditableText).first, 'portal');
    await app.settle();
    expect(find.text('Mobile App Launch'), findsNothing);
    await tester.enterText(find.byType(EditableText).first, 'zzz');
    await app.settle();
    await app.tapText('Clear filters');
    expect(find.text('Mobile App Launch'), findsWidgets);
    await app.tapText('Filter');
    await tester.tapAt(const Offset(180, 10));
    await app.settle();
    await app.tapText('Customer Portal Revamp');
    expect(app.detail('mock-portal').name, 'Customer Portal Revamp');
    await app.finish();
  });
}
