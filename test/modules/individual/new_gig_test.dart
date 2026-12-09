import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sabi_pipu_tms/modules/individual/application/new_gig.dart';

const _brand = (name: 'Logo & brand identity', purpose: 'A brand pack');
String _stage(int n) => 'Stage $n';

void main() {
  late ProviderContainer c;
  NewGigController form() => c.read(newGigProvider('ws').notifier);
  NewGigState state() => c.read(newGigProvider('ws'));

  setUp(() {
    c = ProviderContainer.test();
    c.listen(newGigProvider('ws'), (_, _) {});
  });

  test('a template fills the stages, milestones and tasks', () {
    form().pick('brand', _brand, 'Stage 1');
    final s = state();
    expect(
      (s.template, s.name, s.outcome),
      ('brand', 'Logo & brand identity', 'A brand pack'),
    );
    expect(s.stages.map((x) => x.name), [
      'Brief agreed',
      'Concepts shared',
      'Final files delivered',
    ]);
    expect(s.stages.map((x) => x.milestone), [false, true, true]);
    expect(s.taskCount, 7);
    // Like the web, the end is two weeks after today's start.
    expect(s.end.difference(s.start).inDays, 14);
    expect(s.ready, isTrue);
  });

  test('blank starts with one empty milestone stage', () {
    form().pick(null, null, 'Stage 1');
    var s = state();
    expect(s.stages.single.name, 'Stage 1');
    expect(s.stages.single.milestone, isTrue);
    expect(s.ready, isFalse);
    form()
      ..setName('Website')
      ..addTask(s.stages.single.id, '  Homepage ')
      ..addTask(s.stages.single.id, '   ');
    s = state();
    expect(s.stages.single.tasks.map((t) => (t.title, t.days)), [
      ('Homepage', 1),
    ]);
    expect(s.ready, isTrue);
    form().setEnd(s.start.subtract(const Duration(days: 1)));
    expect((state().badDates, state().ready), (true, false));
  });

  test('tasks keep 1 to 60 days and the last stage stays', () {
    form().pick(null, null, 'Stage 1');
    final stage = state().stages.single.id;
    form().addTask(stage, 'Design');
    final task = state().stages.single.tasks.single.id;
    form().taskDays(stage, task, 0);
    expect(state().stages.single.tasks.single.days, 1);
    form().taskDays(stage, task, 99);
    expect(state().stages.single.tasks.single.days, 60);
    form().removeStage(stage);
    expect(state().stages, hasLength(1));
    form().addStage('Stage 2');
    form().removeStage(stage);
    expect(state().stages.single.name, 'Stage 2');
  });

  test('the plan follows the stages, as the web builds it', () {
    form().pick('brand', _brand, 'Stage 1');
    final first = state().stages.first.id;
    form()
      ..renameStage(first, '  ')
      ..setPeople({form().me, 'u2'});
    final plan = form().plan(stageName: _stage);
    final project = plan.project;
    expect(project.approvalPolicy, 'pm');
    expect(project.memberIds, ['u2']);
    expect(project.target, state().end);
    final deliverables = (project.plan['deliverables'] as List).cast<Map>();
    // An unnamed stage takes its number.
    expect(deliverables.map((d) => d['name']), [
      'Stage 1',
      'Concepts shared',
      'Final files delivered',
    ]);
    expect(project.plan['tasks'], hasLength(7));
    expect(plan.milestones.map((m) => m.name), [
      'Concepts shared',
      'Final files delivered',
    ]);
    // The end date dates the last milestone.
    expect(plan.milestones.last.due, state().end);
  });
}
