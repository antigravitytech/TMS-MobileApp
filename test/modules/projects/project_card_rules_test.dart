import 'package:flutter_test/flutter_test.dart';
import 'package:sabi_pipu_tms/modules/projects/domain/project.dart';
import 'package:sabi_pipu_tms/modules/projects/domain/project_members.dart';
import 'package:sabi_pipu_tms/modules/projects/domain/project_plan.dart';
import 'package:sabi_pipu_tms/modules/projects/domain/project_rules.dart';

Deliverable _d(String id, DeliverableState state) =>
    Deliverable(id: id, name: id, owner: 'a', reviewer: 'b', state: state);

ProjectDetail _plan({bool closed = false}) => ProjectDetail(
  id: 'p1',
  name: 'Launch',
  health: ProjectHealth.onTrack,
  me: 'a',
  people: const {'a': 'Ada', 'b': 'Bayo'},
  closed: closed,
  deliverables: [
    _d('d1', DeliverableState.accepted),
    _d('d2', DeliverableState.submitted),
    _d('d3', DeliverableState.inProgress),
    _d('d4', DeliverableState.notStarted),
  ],
);

void main() {
  test('accepted is the share of deliverables accepted', () {
    expect(acceptedPercent(_plan()), 25);
  });

  test('a closed plan reads as closed, whatever its health', () {
    expect(planHealth(_plan(closed: true)), ProjectHealth.closed);
    expect(planHealth(_plan()), isNot(ProjectHealth.closed));
  });

  test('the card takes its figures from the plan', () {
    const item = ProjectItem(
      id: 'p1',
      name: 'Launch',
      health: ProjectHealth.offTrack,
      owner: 'Ada',
      mode: 'Simple',
    );
    final card = withPlan(item, _plan(closed: true), draft: true);
    expect(card.health, ProjectHealth.closed);
    expect(card.accepted, 25);
    expect(card.draft, isTrue);
  });

  test('roles follow the project mode and keep an unusual current role', () {
    expect(projectRolesFor('Simple'), ['project_manager', 'member', 'viewer']);
    expect(projectRolesFor('Intermediate'), contains('reviewer'));
    expect(projectRolesFor('Advanced'), containsAll(['sponsor', 'finance']));
    expect(projectRolesFor('Simple', 'finance').last, 'finance');
  });
}
