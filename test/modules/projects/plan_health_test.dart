import 'package:flutter_test/flutter_test.dart';
import 'package:sabi_pipu_tms/modules/projects/domain/plan_editor.dart';
import 'package:sabi_pipu_tms/modules/projects/domain/plan_schedule.dart';
import 'package:sabi_pipu_tms/modules/projects/domain/project.dart';
import 'package:sabi_pipu_tms/modules/projects/domain/project_detail.dart';
import 'package:sabi_pipu_tms/modules/projects/domain/project_health.dart';
import 'package:sabi_pipu_tms/modules/projects/domain/project_plan.dart';
import 'package:sabi_pipu_tms/modules/projects/domain/project_roles.dart';

import 'project_fixtures.dart';

void main() {
  final day = DateTime(2026, 11, 2);
  Map<String, dynamic> due(int days, {String state = 'doing'}) => {
    'activity': [
      {'at': '2026-11-02T08:00:00Z', 'who': 'me', 'text': 'Edited'},
    ],
    'start': '2026-11-02',
    'deliverables': [deliverableJson('d')],
    'tasks': [
      taskJson('t', {
        'start': '2026-11-02',
        'duration': days,
        'state': state,
        if (state == 'blocked')
          'blocker': {
            'reason': 'No power',
            'help': 'Generator',
            'owner': 'ada',
            'check': '2026-11-04',
            'release_blocking': true,
          },
      }),
    ],
    'milestones': [
      {
        'id': 'm',
        'name': 'Design',
        'date': '2026-11-06',
        'deliverables': ['d'],
      },
    ],
  };
  PlanHealth at(ProjectPlan p, DateTime d) =>
      planHealth(p, PlanSchedule.of(p, asOf: d), asOf: d);
  PlanHealth of(Map<String, dynamic> more) => at(plan(more), day);

  test('lateness is green, amber to five days, then red', () {
    expect(of(due(5)).schedule, HealthLevel.green);
    final late = of(due(8));
    expect(late.overall, OverallHealth.amber);
    expect(late.scheduleReasons.map((r) => r.key), contains('milestoneLate'));
    expect(of(due(12)).overall, OverallHealth.red);
  });

  test('an overdue deliverable counts to today, and says so', () {
    final p = plan({
      ...due(1, state: 'done'),
      'milestones': [
        {
          'id': 'm',
          'name': 'Later',
          'date': '2026-12-30',
          'deliverables': ['d'],
        },
      ],
      'deliverables': [
        deliverableJson('d', {'due': '2026-11-04'}),
      ],
    });
    // Monday 9 November: three working days after Wednesday the 4th.
    final why = at(p, DateTime(2026, 11, 9)).scheduleReasons.first;
    expect((why.key, why.facts['count']), ('deliverableLate', 3));
    expect(why.facts['forecast'], DateTime(2026, 11, 9));
  });

  test('a blocker that stops the release makes it red', () {
    expect(of(due(2, state: 'blocked')).quality, HealthLevel.red);
  });

  test("a manager's own judgement shows until it ends", () {
    final p = plan(due(5));
    PlanEditor(p, me: 'me').overrideHealth('red', DateTime(2026, 11, 9), 'Why');
    expect(at(p, day).overall, OverallHealth.red);
    expect(at(p, day).computed, OverallHealth.green);
    expect(
      at(p, DateTime(2026, 11, 10)).overall,
      at(p, DateTime(2026, 11, 10)).computed,
    );
  });

  test('a card says what its plan says', () {
    String iso(int days) => DateTime.now()
        .add(Duration(days: days))
        .toIso8601String()
        .substring(0, 10);
    final p = plan({
      'mode': 'Intermediate',
      'outcome': 'Shop open',
      'migrated': true,
      'deliverables': [deliverableJson('d')],
      'tasks': [
        taskJson('t', {'start': iso(0), 'duration': 30, 'state': 'doing'}),
      ],
      'milestones': [
        {
          'id': 'm',
          'name': 'Opening',
          'date': iso(7),
          'deliverables': ['d'],
        },
      ],
    });
    final card = cardWithPlan(
      const ProjectItem(
        id: 'p1',
        name: 'Shop',
        health: ProjectHealth.onTrack,
        owner: 'Ari',
      ),
      p,
    );
    expect(card.health, ProjectHealth.offTrack);
    expect(card.reason!.key, 'milestoneLate');
    expect(card.outcome, 'Shop open');
    expect(card.migrated, isTrue);
  });

  test('an unknown field survives a save', () {
    final p = plan({
      'future_field': {'x': 1},
      'deliverables': [
        deliverableJson('d', {'extra': 'kept'}),
      ],
      'tasks': [
        taskJson('t', {'task_id': 'real-1'}),
      ],
    });
    final saved = p.clone().toSave();
    expect(saved['future_field'], {'x': 1});
    expect((saved['deliverables'] as List).single['extra'], 'kept');
    expect((saved['tasks'] as List).single['task_id'], 'real-1');
  });

  group('changes', () {
    const budget = {
      'budget': {'cap': 100, 'remaining': 100, 'entries': <Object>[]},
    };

    test('an approved scope change is applied with a new baseline', () {
      final p = plan({'mode': 'Intermediate', ...budget, ...due(3)});
      final edit = PlanEditor(p, me: 'me');
      expect(edit.approveBaseline(), isTrue);
      edit.requestChange(
        title: 'Add a page',
        cost: 50,
        deliverable: 'Second page',
      );
      edit.decideChange(p.changes.single.id, approve: true);
      expect(p.changes.single.status, ChangeStatus.approved);
      expect(p.deliverables.map((d) => d.name), contains('Second page'));
      expect(p.budget.cap, 150);
      expect(p.baselines, hasLength(2));
    });

    test('leaving hands over open work and reviews', () {
      final p = plan({
        'accept_owner': 'ada',
        'accept_owners': ['ada'],
        'deliverables': [
          deliverableJson('d', {'owner': 'ada'}),
        ],
        'tasks': [
          taskJson('a', {'owner': 'ada'}),
          taskJson('b', {'owner': 'ada', 'state': 'done'}),
        ],
      });
      PlanEditor(p, me: 'me', managers: ['me']).handOverAll('ada', 'ben');
      expect(p.task('a')!.owner, 'ben');
      expect(p.deliverables.single.owner, 'ben');
      expect(p.confirmers, isNot(contains('ada')));
    });
  });
}
