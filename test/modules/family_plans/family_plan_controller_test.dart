import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sabi_pipu_tms/modules/workspace/data/local_workspace_store.dart';
import 'package:sabi_pipu_tms/modules/family/data/family_reference.dart';
import 'package:sabi_pipu_tms/modules/workspace/domain/local_workspace.dart';
import 'package:sabi_pipu_tms/modules/workspace/application/local_workspaces.dart';
import 'package:sabi_pipu_tms/modules/family_plans/application/family_plan_controller.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'plan creation keeps selected steps, assigns owners, and persists progress',
    () async {
      SharedPreferences.setMockInitialValues({});
      await LocalWorkspaceStore(await SharedPreferences.getInstance()).save(
        WorkspaceDirectory(activeId: 'family', workspaces: [familyReference()]),
      );
      final container = ProviderContainer();
      addTearDown(container.dispose);
      await container.read(localWorkspacesProvider.future);
      final subscription = container.listen(
        familyPlanControllerProvider('family'),
        (_, _) {},
      );
      addTearDown(subscription.close);
      final d = container.read(familyPlanControllerProvider('family'));
      await d.refresh();
      d.start(0);
      d.toggleStep(2);
      d.toggleStep(7);
      expect(d.kept, 7);
      final steps = List.generate(9, (i) => 'Step $i');
      expect(await d.create('Family trip', steps), isNull);
      final plan = d.plans.single;
      expect(plan.steps, hasLength(7));
      expect(plan.steps.map((step) => step.title), isNot(contains('Step 2')));
      expect(plan.steps.take(4).map((step) => step.owner), [
        'Ada',
        'Funmi',
        'Ibrahim',
        'Tobi',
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
      restored.start(5);
      expect(restored.total, 3);
      for (var i = 0; i < 3; i++) {
        restored.toggleStep(i);
      }
      expect(
        await restored.create('Our plan', ['First', 'Second', 'Third']),
        isNotNull,
      );
      restored.toggleStep(0);
      restored.changeMode(2);
      expect(
        await restored.create('Our plan', ['First', 'Second', 'Third']),
        isNull,
      );
      expect(restored.plans.single.title, 'Our plan');
      expect(restored.plans.single.steps.map((step) => step.title), ['First']);
      final record = container
          .read(localWorkspacesProvider)
          .requireValue
          .active!
          .records
          .singleWhere((record) => record.fields['familyPlan'] == 'true');
      expect(record.fields['mode'], '2');
    },
  );
}
