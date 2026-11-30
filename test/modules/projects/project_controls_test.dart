import 'package:flutter_test/flutter_test.dart';
import 'package:sabi_pipu_tms/modules/projects/data/mock_project_controls.dart';
import 'package:sabi_pipu_tms/modules/projects/domain/controls_rules.dart';
import 'package:sabi_pipu_tms/modules/projects/domain/controls_workflow.dart';
import 'package:sabi_pipu_tms/modules/projects/domain/project.dart';
import 'package:sabi_pipu_tms/modules/projects/domain/project_controls.dart';
import 'package:sabi_pipu_tms/modules/projects/domain/project_plan.dart';
import 'package:sabi_pipu_tms/modules/projects/domain/rescue_rules.dart';

ProjectDetail _pos() {
  const item = ProjectItem(
    id: 'mock-pos',
    name: 'POS rollout',
    health: ProjectHealth.offTrack,
    owner: 'Ibrahim Musa',
    mode: 'Advanced',
  );
  final s = seededControls(item, 'Ibrahim Musa')!;
  return ProjectDetail(
    id: item.id,
    name: item.name,
    health: item.health,
    me: 'Ibrahim Musa',
    people: const {
      'Ibrahim Musa': 'Ibrahim Musa',
      'Tunde Bakare': 'Tunde Bakare',
      'Sarah Johnson': 'Sarah Johnson',
    },
    mode: 'Advanced',
    canManage: true,
    deliverables: s.deliverables,
    tasks: s.tasks,
    milestones: s.milestones,
    controls: s.controls,
  );
}

void main() {
  test('money follows the web definitions', () {
    final m = money(_pos());
    expect(m.actual, 4.5e6);
    expect(m.commitments, 1.2e6);
    // Abuja, Kano and the handover still have 6m budgeted, less the 1.2m
    // already committed.
    expect(m.remaining, 4.8e6);
    expect(m.forecast, 10.5e6);
    expect(m.available, 4.3e6);
    expect(m.exposure, closeTo(1.05, .001));
  });

  test('commitments net off the actuals that invoice them', () {
    final p = _pos();
    final paid = p.addEntry(
      BudgetEntry(
        id: 'x',
        kind: EntryKind.actual,
        amount: 1e6,
        label: 'Terminals invoice',
        consumes: 'e3',
        at: DateTime.now(),
      ),
      DateTime.now(),
    );
    expect(money(paid).commitments, 200e3);
    expect(money(paid).actual, 5.5e6);
  });

  test('earned value uses accepted deliverables and the cost curve', () {
    final ev = earnedValue(_pos(), DateTime.now())!;
    expect(ev.ev, 4e6);
    expect(ev.pv, 5e6);
    expect(ev.ac, 4.5e6);
  });

  test('the overloaded engineer shows as a capacity conflict', () {
    final p = _pos();
    final conflicts = capacityConflicts(p, DateTime.now());
    expect(conflicts.first.person, 'Tunde Bakare');
    expect(conflicts.first.share, greaterThan(1));
    final kinds = exceptions(p, DateTime.now()).map((e) => e.kind).toSet();
    expect(
      kinds,
      containsAll([
        ExceptionKind.milestone,
        ExceptionKind.budget,
        ExceptionKind.capacity,
        ExceptionKind.gate,
      ]),
    );
  });

  test('a slip ripples down the dependency chain only', () {
    final p = _pos();
    final moved = ripple(p.tasks, 'pos-t6', 2);
    final before = {for (final t in p.tasks) t.id: t.end};
    final after = {for (final t in moved) t.id: t.end};
    expect(after['pos-t5'], before['pos-t5']);
    expect(after['pos-t6']!.isAfter(before['pos-t6']!), isTrue);
    expect(after['pos-t9']!.isAfter(before['pos-t9']!), isTrue);
  });

  test('rescue options and committing one', () {
    final p = _pos();
    final options = rescueOptions(p);
    expect(options.map((o) => o.kind), RescueKind.values);
    final capacity = options[1];
    expect(capacity.cost, greaterThan(0));
    expect(options[2].subject, 'Staff trained & handed over');
    expect(options[2].cost, -1e6);
    final committed = p.commitRescue(options[2], DateTime.now());
    expect(committed.controls.baselines.last.version, 2);
    expect(
      committed.deliverables
          .firstWhere((d) => d.name == options[2].subject)
          .state,
      DeliverableState.cancelled,
    );
  });

  test('governance steps and reports are recorded', () {
    final now = DateTime.now();
    var p = _pos();
    final gate = p.controls.gates.firstWhere(
      (g) => g.status == GateStatus.requested,
    );
    p = p.setGate(gate, GateStatus.conditional, now, reason: 'Rota by Friday');
    expect(
      p.controls.gates.firstWhere((g) => g.id == gate.id).status,
      GateStatus.conditional,
    );
    p = p.decide(p.controls.decisions.single, true, now);
    expect(p.controls.decisions.single.decided, isTrue);
    expect(weeklyReport(p, now).decisions, isEmpty);
    p = p.closeRisk(p.controls.risks.first, now);
    expect(p.controls.risks.first.open, isFalse);
    p = p
        .saveSnapshot('Abuja slipped a week', now)
        .changeMode('Intermediate', now);
    expect(p.controls.snapshots.single.narrative, 'Abuja slipped a week');
    expect(p.mode, 'Intermediate');
    expect(p.activity, hasLength(5));
  });
}
