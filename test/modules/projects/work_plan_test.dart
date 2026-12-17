import 'package:flutter_test/flutter_test.dart';
import 'package:sabi_pipu_tms/modules/projects/domain/project_draft.dart';
import 'package:sabi_pipu_tms/modules/projects/domain/project_templates.dart';
import 'package:sabi_pipu_tms/modules/projects/domain/project_wizard.dart';
import 'package:sabi_pipu_tms/modules/projects/domain/work_plan.dart';
import 'package:sabi_pipu_tms/modules/workspace/domain/workspace_kind.dart';

void main() {
  var n = 0;
  String id(String prefix) => '$prefix${n++}';
  // Far enough ahead that today never moves the dates.
  final monday = DateTime(2027, 2, 1);

  TemplateDeliverable made(
    String key,
    List<TemplateTask> tasks, {
    List<String> after = const [],
  }) => newTemplateDeliverable().copyWith(
    key: key,
    name: key,
    tasks: tasks,
    after: after,
  );
  ProjectTemplate of(List<TemplateDeliverable> list) => planFromList(list);
  BuiltPlan build(ProjectTemplate t, {DateTime? due}) => buildPlan(
    t,
    PlanInputs(owner: 'me', accept: 'me', start: monday, due: due),
    newId: id,
  );

  test('each workspace kind gets the web app\'s templates', () {
    expect(templatesFor(WorkspaceKind.business).map((t) => t.key), [
      'outreach',
      'onboarding',
      'website',
      'release',
      'rollout',
    ]);
    expect(templatesFor(WorkspaceKind.family), hasLength(5));
    expect(templatesFor(WorkspaceKind.individual), hasLength(10));
    expect(templatesFor(WorkspaceKind.church), hasLength(8));
  });

  test('every built-in template builds a plan that schedules', () {
    for (final kind in WorkspaceKind.values) {
      for (final t in templatesFor(kind)) {
        expect(templateIssues(t), isEmpty, reason: t.key);
        final built = build(t.toEdit());
        expect(built.schedule.ok, isTrue, reason: t.key);
        expect(built.taskCount, t.taskCount, reason: t.key);
        expect(built.milestones, isNotEmpty, reason: t.key);
      }
    }
  });

  test('tasks run in turn, and work that waits starts after', () {
    final built = build(
      of([
        made('one', [newTemplateTask('a', 2), newTemplateTask('b', 3)]),
        made('two', [newTemplateTask('c')], after: ['one']),
      ]),
    );
    final [a, b, c] = built.document.tasks;
    final s = built.schedule;
    expect((s[a.id]!.start, s[a.id]!.end), (monday, DateTime(2027, 2, 2)));
    expect(s[b.id]!.start, DateTime(2027, 2, 3));
    expect(s[b.id]!.end, DateTime(2027, 2, 5));
    expect(s[c.id]!.start, DateTime(2027, 2, 8));
    expect(built.workingDays, 6);
    expect(built.lateBy(DateTime(2027, 2, 5)), 1);
    expect(built.lateBy(null), 0);
  });

  test('a date it is needed by dates the last milestone', () {
    final built = build(
      of([
        made('one', [newTemplateTask('a')]),
      ]),
      due: DateTime(2027, 3, 1),
    );
    expect(built.milestones.last.date, DateTime(2027, 3));
  });

  test('moving tasks never leaves one waiting for a later one', () {
    final a = newTemplateTask('a'), b = newTemplateTask('b');
    final c = newTemplateTask('c').copyWith(deps: () => [0]);
    final before = [a, b, c];
    expect(reorderTasks(before, [b, a, c])[2].deps, [1]);
    expect(reorderTasks(before, [c, a, b])[0].deps, isEmpty);
  });

  test('a chain of deliverables stays a chain when one goes', () {
    final [x, y, z] = [
      made('x', const []),
      made('y', const [], after: ['x']),
      made('z', const [], after: ['y']),
    ];
    final left = relink([x, y, z], [x, z]);
    expect(left.last.after, ['x']);
  });

  test('a pasted list becomes deliverables with tasks and days', () {
    final list = parseWorkList(
      'Design:\n- Sketch (2 days)\n- Review\n\n# Build\n1. Code 3d\n',
      'Work',
    );
    expect([for (final d in list) d.name], ['Design', 'Build']);
    expect([for (final t in list.first.tasks) t.title], ['Sketch', 'Review']);
    expect(list.first.tasks.first.duration, 2);
    expect(templateIssues(planFromList(list)), isEmpty);
    expect(parseWorkList('  \n', 'Work'), isEmpty);
  });

  test('a saved template keeps the work and drops the people', () {
    final t = of([
      made('one', [newTemplateTask('a').copyWith(owner: () => 'ada')]),
    ]);
    final back = ProjectTemplate.fromJson(t.asTemplate().toJson());
    expect(back.deliverables.single.tasks.single.title, 'a');
    expect(back.deliverables.single.tasks.single.owner, isNull);
  });

  group('drafts', () {
    ProjectDraft draft(String id, int day, {String name = 'x', String? sync}) =>
        ProjectDraft(
          id: id,
          owner: 'me',
          start: monday,
          name: name,
          updatedAt: '2026-12-${day.toString().padLeft(2, '0')}T08:00:00.000Z',
          team: const [(id: 'me', role: 'project_manager', title: '')],
          synced: sync,
        );

    test('the newest copy wins, newest first', () {
      final merged = mergeDrafts(
        [draft('a', 9, name: 'mine'), draft('b', 1, name: 'old')],
        [draft('a', 3, name: 'theirs'), draft('b', 5, name: 'new')],
      );
      expect([for (final d in merged) d.name], ['mine', 'new']);
    });

    test('a draft deleted elsewhere goes; an unsent one stays', () {
      final sent = draft('a', 2);
      final merged = mergeDrafts([
        draft('a', 2, sync: sent.updatedAt),
        draft('b', 3),
      ], const []);
      expect([for (final d in merged) d.id], ['b']);
    });

    test('a draft survives being sent and read back', () {
      final d = draft('a', 2, name: 'Launch').copyWith(
        step: 3,
        due: () => DateTime(2027, 3),
        confidential: true,
        everyone: true,
        plan: () => builtInTemplate('website')!.toEdit(),
      );
      final back = ProjectDraft.fromJson(d.toJson())!;
      expect(back.toJson(), d.toJson());
      expect(ProjectDraft.fromJson(const {'id': 'x'}), isNull);
    });
  });
}
