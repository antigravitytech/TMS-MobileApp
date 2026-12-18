import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sabi_pipu_tms/modules/family/data/family_reference.dart';
import 'package:sabi_pipu_tms/modules/family_plans/application/family_plan_controller.dart';
import 'package:sabi_pipu_tms/modules/family_plans/application/new_family_plan.dart';
import 'package:sabi_pipu_tms/modules/family_plans/domain/family_plan_schedule.dart';
import 'package:sabi_pipu_tms/modules/workspace/application/local_workspaces.dart';
import 'package:sabi_pipu_tms/modules/workspace/data/local_workspace_store.dart';
import 'package:sabi_pipu_tms/modules/workspace/domain/local_workspace.dart';
import 'package:shared_preferences/shared_preferences.dart';

FamilyTemplateText _trip() => (
  name: 'Family trip',
  stages: ['Itinerary', 'Booked', 'Packed', 'Go'],
  steps: List.generate(9, (i) => 'Step $i'),
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<ProviderContainer> start() async {
    SharedPreferences.setMockInitialValues({});
    await LocalWorkspaceStore(await SharedPreferences.getInstance()).save(
      WorkspaceDirectory(activeId: 'family', workspaces: [familyReference()]),
    );
    final container = ProviderContainer();
    addTearDown(container.dispose);
    await container.read(localWorkspacesProvider.future);
    final plans = container.listen(
      familyPlanControllerProvider('family'),
      (_, _) {},
    );
    final form = container.listen(newFamilyPlanProvider('family'), (_, _) {});
    addTearDown(plans.close);
    addTearDown(form.close);
    await container.read(familyPlanControllerProvider('family')).refresh();
    return container;
  }

  test(
    'a template fills the name, stages and steps; blank starts empty',
    () async {
      final container = await start();
      final form = container.read(newFamilyPlanProvider('family').notifier);
      form.pick('trip', _trip());
      var state = container.read(newFamilyPlanProvider('family'));
      expect(state.name, 'Family trip');
      expect(state.steps, hasLength(9));
      expect(state.stages, ['Itinerary', 'Booked', 'Packed', 'Go']);
      expect(state.ready, isTrue);

      form.pick(null, null);
      state = container.read(newFamilyPlanProvider('family'));
      expect(state.template, isNull);
      expect(state.name, isEmpty);
      expect(state.steps, isEmpty);
      expect(state.ready, isFalse);
    },
  );

  test(
    'Simple plans keep ticked steps, assign owners and persist progress',
    () async {
      final container = await start();
      final form = container.read(newFamilyPlanProvider('family').notifier);
      final d = container.read(familyPlanControllerProvider('family'));
      form.pick('trip', _trip());
      for (final p in d.people.where((p) => p.id != 'Ibrahim')) {
        form.toggleMember(p.id, d.people, live: false);
      }
      form.toggleStep(2);
      form.toggleStep(7);
      form.addStep('Water the plants', 'Itinerary');
      expect(
        container.read(newFamilyPlanProvider('family')).kept,
        hasLength(8),
      );
      expect(await form.create(live: false), isNull);

      final plan = d.plans.single;
      expect(plan.steps, hasLength(8));
      expect(plan.steps.map((step) => step.title), isNot(contains('Step 2')));
      expect(plan.steps.last.title, 'Water the plants');
      expect(plan.steps.take(4).map((step) => step.owner), [
        'Ada',
        'Bisi',
        'Funmi',
        'Ibrahim',
      ]);
      final step = plan.steps.firstWhere((step) => step.title == 'Step 5');
      expect(await d.act(plan, step), isNull);
      expect(d.plans.single.completed, 1);

      container.invalidate(familyPlanControllerProvider('family'));
      final restored = container.read(familyPlanControllerProvider('family'));
      await restored.refresh();
      expect(
        restored.plans.single.steps
            .firstWhere((step) => step.title == 'Step 5')
            .done,
        isTrue,
      );
    },
  );

  test('Intermediate plans save stages, days, owners and the budget', () async {
    final container = await start();
    final form = container.read(newFamilyPlanProvider('family').notifier);
    form.pick('trip', _trip());
    form.level(FamilyPlanLevel.intermediate);
    final steps = container.read(newFamilyPlanProvider('family')).steps;
    form.stepDays(steps.first.id, 99);
    form.stepOwner(steps.first.id, 'Funmi');
    form.renameStage('Go', 'Travel day');
    form.addStep('Add a step', 'Stage 5');
    form.budget('250000');
    final state = container.read(newFamilyPlanProvider('family'));
    expect(state.steps.first.days, 60);
    expect(state.stages.last, 'Stage 5');
    expect(state.stages, contains('Travel day'));

    expect(await form.create(live: false), isNull);
    final record = container
        .read(localWorkspacesProvider)
        .requireValue
        .active!
        .records
        .singleWhere((record) => record.fields['familyPlan'] == 'true');
    expect(record.fields['mode'], '1');
    expect(record.fields['budget'], '250000');
    expect(record.fields['owner0'], 'Funmi');
    expect(record.fields['days0'], '60');
    expect(record.fields['stage8'], 'Travel day');
    expect(record.fields['stage9'], 'Stage 5');
  });

  test('a plan needs a name of two letters and one ticked step', () async {
    final container = await start();
    final form = container.read(newFamilyPlanProvider('family').notifier);
    form.pick(null, null);
    form.name('A');
    form.addStep('Only step', 'Stage 1');
    expect(container.read(newFamilyPlanProvider('family')).ready, isFalse);
    expect(await form.create(live: false), isNotNull);
    form.name('Our plan');
    form.toggleStep(0);
    expect(container.read(newFamilyPlanProvider('family')).ready, isFalse);
    form.toggleStep(0);
    expect(await form.create(live: false), isNull);
    final plans = container.read(familyPlanControllerProvider('family')).plans;
    expect(plans.single.title, 'Our plan');
  });

  test('schedule spreads Intermediate steps up to the plan date', () {
    final now = DateTime(2026, 12, 4);
    final pending = familyPlanSchedule((
      title: 'Trip',
      mode: 1,
      steps: [
        (title: 'A', stage: 'One', owner: null, days: 3),
        (title: 'B', stage: 'Two', owner: 'x', days: 10),
      ],
      members: [(id: 'm', name: 'M', photo: null)],
      date: DateTime(2026, 12, 10),
      budget: null,
    ), now: now);
    expect(pending.dueDate, '2026-12-10');
    expect(pending.steps.map((s) => s.due), ['2026-12-07', '2026-12-10']);
    expect(pending.steps.map((s) => s.position), [0, 1]);
    expect(pending.steps.map((s) => s.assignee), ['m', 'x']);

    final simple = familyPlanSchedule((
      title: 'Trip',
      mode: 0,
      steps: [(title: 'A', stage: null, owner: null, days: 1)],
      members: [(id: 'm', name: 'M', photo: null)],
      date: null,
      budget: null,
    ), now: now);
    expect(simple.dueDate, '2027-01-03');
    expect(simple.steps.single.milestone, 'A');
  });
}
