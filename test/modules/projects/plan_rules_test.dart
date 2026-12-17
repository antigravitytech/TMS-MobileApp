import 'package:flutter_test/flutter_test.dart';
import 'package:sabi_pipu_tms/modules/projects/domain/plan_editor.dart';
import 'package:sabi_pipu_tms/modules/projects/domain/plan_schedule.dart';
import 'package:sabi_pipu_tms/modules/projects/domain/project_automations.dart';
import 'package:sabi_pipu_tms/modules/projects/domain/project_capacity.dart';
import 'package:sabi_pipu_tms/modules/projects/domain/project_health.dart';
import 'package:sabi_pipu_tms/modules/projects/domain/project_money.dart';
import 'package:sabi_pipu_tms/modules/projects/domain/project_plan.dart';
import 'package:sabi_pipu_tms/modules/projects/domain/project_roles.dart';
import 'package:sabi_pipu_tms/modules/projects/domain/work_calendar.dart';

import 'project_fixtures.dart';

/// The web engine's own acceptance checks (its `selfTest.ts`), so both apps
/// answer the same for the same plan. The AC numbers are the web's.
void main() {
  PlanHealth healthOf(ProjectPlan p) => planHealth(p, PlanSchedule.of(p));
  Map<String, dynamic> gate() => {
    'gates': [
      {
        'id': 'g1',
        'name': 'Gate',
        'mandatory': true,
        'status': 'requested',
        'evidence': <Object>[],
        'conditions': <Object>[],
      },
    ],
  };
  Map<String, dynamic> milestone() => {
    'milestones': [
      {
        'id': 'm',
        'name': 'M',
        'date': '2026-12-01',
        'deliverables': <Object>[],
      },
    ],
  };

  test('AC-01 an empty plan is not assessed', () {
    final p = plan();
    expect(healthOf(p).overall, OverallHealth.notAssessed);
    expect(deliveryProgress(p).share, isNull);
    expect(taskProgress(p).share, isNull);
  });

  test('AC-02 accepted delivery is not tasks done', () {
    final p = plan({
      'deliverables': [
        deliverableJson('d1', {'state': 'accepted', 'accepted_version': 1}),
        deliverableJson('d2', {'state': 'in_progress'}),
      ],
      'tasks': [
        for (var i = 0; i < 10; i++)
          taskJson('t$i', {
            'deliverable': i < 9 ? 'd1' : 'd2',
            'state': i < 9 ? 'done' : 'todo',
          }),
      ],
    });
    expect(taskProgress(p).share, .9);
    expect(deliveryProgress(p).share, .5);
  });

  test('AC-03 a material edit needs approval again', () {
    final p = plan({
      'deliverables': [
        deliverableJson('d1', {
          'state': 'accepted',
          'version': 2,
          'accepted_version': 2,
        }),
      ],
    });
    expect(deliveryProgress(p).share, 1);
    PlanEditor(p, me: 'me').materialEdit('d1');
    expect(p.deliverables.single.version, 3);
    expect(p.deliverables.single.state, DeliverableState.changed);
    expect(deliveryProgress(p).share, 0);
  });

  test('AC-04 dates skip weekends and public holidays', () {
    final p = plan({
      'start': '2026-12-23',
      'tasks': [
        taskJson('a', {'duration': 2, 'start': '2026-12-23', 'state': 'done'}),
        taskJson('b', {
          'deps': [after('a')],
        }),
      ],
    });
    final s = PlanSchedule.of(p, asOf: DateTime(2026, 12));
    expect(s['b']!.start, DateTime(2026, 12, 29));
  });

  test('AC-05 a loop is found and named', () {
    final p = plan({
      'tasks': [
        for (final (id, before) in [('A', 'C'), ('B', 'A'), ('C', 'B')])
          taskJson(id, {
            'deps': [after(before)],
          }),
      ],
    });
    final s = PlanSchedule.of(p);
    expect(s.ok, isFalse);
    expect(s.cycle, hasLength(4));
    expect(s.cycle.first, s.cycle.last);
  });

  test('AC-06 only leaf tasks count, and cancelled ones apart', () {
    final c = taskProgress(
      plan({
        'tasks': [
          taskJson('P'),
          taskJson('s1', {'parent': 'P', 'state': 'done'}),
          taskJson('s2', {'parent': 'P', 'state': 'done'}),
          taskJson('x', {'state': 'cancelled'}),
        ],
      }),
    );
    expect((c.done, c.total, c.cancelled), (2, 2, 1));
  });

  test('AC-07 a week counts each project once and leaves out leave', () {
    final monday = DateTime(2026, 11, 16);
    NamedPlan of(String id) => (
      name: id,
      plan: plan({
        'project_id': id,
        'tasks': [
          taskJson('t', {
            'owner': 'zz',
            'effort': 20,
            'duration': 5,
            'state': 'doing',
          }),
        ],
      }),
    );
    final week = weekLoad(
      'zz',
      monday,
      [of('p1'), of('p2'), of('p1')],
      [
        (
          person: 'zz',
          from: addDays(monday, 3),
          to: addDays(monday, 4),
          reason: '',
        ),
      ],
      asOf: monday,
    );
    expect((week.capacity, week.hours), (24, 40));
    expect(week.items, hasLength(2));
  });

  test('AC-08 an invoice uses up its commitment, once', () {
    final p = plan({
      'budget': {
        'cap': 1000000,
        'remaining': 100000,
        'entries': [
          {
            'id': 'k1',
            'kind': 'commitment',
            'amount': 300000,
            'label': '',
            'at': '2026-11-16',
          },
        ],
      },
    });
    expect(money(p).forecast, 400000);
    bool invoice() => PlanEditor(p, me: 'me').addEntry(
      kind: EntryKind.actual,
      amount: 200000,
      label: 'Invoice',
      consumes: 'k1',
      invoice: 'INV-9',
    );
    expect(invoice(), isTrue);
    expect(invoice(), isFalse);
    final m = money(p);
    expect((m.actual, m.outstanding, m.forecast), (200000, 100000, 400000));
  });

  test('AC-09 earned value', () {
    const e = EarnedValue(bac: 10e6, pv: 5e6, ev: 4e6, ac: 4.5e6);
    expect(e.spi, closeTo(.8, 1e-9));
    expect(e.cpi, closeTo(4 / 4.5, 1e-9));
    expect((e.cv, e.sv), (-500000, -1e6));
    expect(e.eac, closeTo(11.25e6, 1));
    const none = EarnedValue(bac: 10e6, pv: 0, ev: 4e6, ac: 0);
    expect((none.spi, none.cpi), (null, null));
  });

  test('AC-13 a simpler level keeps the work and its controls', () {
    final p = plan({
      'mode': 'Advanced',
      ...gate(),
      'tasks': [taskJson('keep')],
    });
    final edit = PlanEditor(p, me: 'me')..changeMode('Simple');
    expect(p.tasks.single.id, 'keep');
    expect(activeControls(p).single.kind, ControlKind.gate);
    edit.changeMode('Advanced');
    expect(activeControls(p), isEmpty);
  });

  test('AC-14 no budget gives no cost health and no earned value', () {
    final p = plan({
      'tasks': [taskJson('t')],
      ...milestone(),
    });
    expect(healthOf(p).cost, HealthLevel.na);
    expect(earnedValue(p), isNull);
  });

  test('AC-15 a snapshot never changes with the plan', () {
    final p = plan(milestone());
    PlanEditor(p, me: 'me').saveSnapshot('week 1');
    p.milestones.single.date = DateTime(2026, 12, 20);
    final facts = p.snapshots.single.toJson()['facts'] as Map;
    expect((facts['milestones'] as List).single['date'], '2026-12-01');
  });

  test('AC-19 an open mandatory gate stops closing', () {
    expect(closeReadiness(plan(gate())).map((r) => r.key), ['gateOpen']);
  });

  test('AC-21 work waits for the work before it', () {
    final p = plan({
      'tasks': [
        taskJson('a'),
        taskJson('b', {
          'deps': [after('a')],
        }),
      ],
    });
    final b = p.task('b')!;
    expect(p.startBlocked(b, PlanTaskState.doing), isTrue);
    p.task('a')!.state = PlanTaskState.done;
    expect(p.startBlocked(b, PlanTaskState.doing), isFalse);
    p.task('a')!.state = PlanTaskState.todo;
    PlanEditor(
      p,
      me: 'me',
    ).startEarly('b', PlanTaskState.doing, 'The room is free');
    expect(b.state, PlanTaskState.doing);
    expect(b.earlyStart!.reason, 'The room is free');
  });

  test('AC-22 nobody confirms their own work unless they are alone', () {
    final p = plan({
      'deliverables': [deliverableJson('d')],
    });
    final d = p.deliverables.single;
    expect(p.confirmersOf(d, ['me', 'pm2']), ['pm2']);
    bool may(String who, List<String> managers) =>
        p.canReview(d, who, managers, manage: true);
    expect(may('me', ['me', 'pm2']), isFalse);
    expect(may('pm2', ['me', 'pm2']), isTrue);
    expect(may('me', ['me']), isTrue);
  });

  test('AC-23 each role changes only what it may', () {
    final p = plan({
      'tasks': [
        taskJson('a', {'owner': 'ada'}),
        taskJson('b', {'owner': 'ben'}),
      ],
    });
    bool may(String role, String who, void Function(ProjectPlan p) change) {
      final next = p.clone();
      change(next);
      return planWriteAllowed(ProjectPermissions.forRole(role), who, p, next);
    }

    expect(
      may('project_manager', 'x', (p) => p.task('b')!.duration = 9),
      isTrue,
    );
    expect(may('member', 'ada', (p) => p.task('a')!.duration = 9), isFalse);
    expect(may('finance', 'x', (p) => p.budget.cap = 5), isTrue);
    expect(may('reviewer', 'x', (p) => p.budget.cap = 5), isFalse);

    // A member's own progress is saved by itself.
    PlanTask? own(String id) {
      final next = p.clone()..task(id)!.state = PlanTaskState.doing;
      return ownTaskEdit(p, next, 'ada');
    }

    expect(own('a')?.id, 'a');
    expect(own('b'), isNull);
  });

  test('AC-24 an automation tells people once', () {
    final p = plan({
      'draft': false,
      'automations': {'AUTO-06': true},
      'deliverables': [deliverableJson('d')],
      'tasks': [
        taskJson('a', {'state': 'done'}),
        taskJson('b', {
          'deps': [after('a')],
        }),
      ],
    });
    int run() => runAutomations(p, managers: ['me'], say: (_) => '');
    expect((run(), run()), (1, 0));
    expect(p.runs, hasLength(1));
  });

  test('AC-25 everyone accepts once, one is enough, a manager stands in', () {
    ProjectPlan of(String rule) => plan({
      'mode': 'Intermediate',
      'accept_owner': 'a',
      'accept_owners': ['a', 'b', 'me'],
      'accept_rule': rule,
      'deliverables': [deliverableJson('d')],
    });
    bool confirm(ProjectPlan p, String who) =>
        p.confirm(p.deliverables.single, who, ['pm'], '2026-11-16');
    final p = of('all');
    final d = p.deliverables.single;
    expect(p.confirmersOf(d, ['pm']), ['a', 'b']);
    expect(confirm(p, 'a'), isFalse);
    expect(p.canReview(d, 'a', ['pm'], manage: false), isFalse);
    expect(confirm(p, 'b'), isTrue);
    expect(confirm(of('any'), 'b'), isTrue);
    expect(confirm(of('all'), 'pm'), isTrue);
  });
}
