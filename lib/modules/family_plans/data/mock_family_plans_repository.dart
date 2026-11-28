import '../../workspace/application/local_workspaces.dart';
import '../../workspace/domain/local_workspace.dart';
import '../../workspace/domain/workspace_kind.dart';
import '../domain/family_plan.dart';
import 'family_plans_repository.dart';

class MockFamilyPlansRepository implements FamilyPlansRepository {
  const MockFamilyPlansRepository(this._directory, this._workspaces);
  final LocalWorkspaces _directory;
  final List<LocalWorkspace> Function() _workspaces;

  @override
  bool get isLive => false;
  @override
  String? get accountId => null;

  static const _people = [
    'Ada',
    'Bisi',
    'Funmi',
    'Ibrahim',
    'Kwame',
    'Sule',
    'Tobi',
  ];
  WorkspaceRecord? _record(String workspaceId) => _workspaces()
      .firstWhere((w) => w.id == workspaceId)
      .items(WorkspaceSection.plans)
      .where((r) => r.fields['familyPlan'] == 'true')
      .lastOrNull;

  @override
  Future<FamilyPlans> load(String workspaceId) async {
    final record = _record(workspaceId);
    return (
      members: [for (final name in _people) (id: name, name: name)],
      plans: [if (record != null) _plan(record)],
      pending: null,
    );
  }

  FamilyPlan _plan(WorkspaceRecord record) {
    final done = record.todos.values.where((item) => item).length;
    final total = record.todos.length;
    return FamilyPlan(
      id: record.id,
      title: record.title,
      completed: done,
      total: total,
      progress: total == 0 ? 0 : done / total,
      steps: [
        for (final (i, entry) in record.todos.entries.indexed)
          FamilyPlanStep(
            id: entry.key,
            title: entry.key,
            owner: record.fields['owner$i'] ?? 'Ibrahim',
            status: entry.value
                ? PlanStepStatus.completed
                : PlanStepStatus.notStarted,
            action: PlanStepAction.toggle,
          ),
      ],
    );
  }

  @override
  Future<void> create(String workspaceId, PlanDraft draft) async {
    final people = draft.members.isEmpty
        ? [(id: 'Ibrahim', name: 'Ibrahim')]
        : draft.members;
    await _directory.saveRecord(
      workspaceId,
      WorkspaceRecord(
        id: _record(workspaceId)?.id ?? '',
        section: WorkspaceSection.plans,
        title: draft.title,
        fields: {
          'familyPlan': 'true',
          'mode': '${draft.mode}',
          for (final (i, _) in draft.steps.indexed)
            'owner$i': people[i % people.length].name,
        },
        todos: {for (final step in draft.steps) step: false},
      ),
    );
  }

  @override
  Future<FamilyPlanStep> act(
    String workspaceId,
    FamilyPlan plan,
    FamilyPlanStep step,
  ) async {
    await _directory.updateRecord(
      workspaceId,
      plan.id,
      (r) => r.copyWith(todos: {...r.todos, step.id: !step.done}),
    );
    return FamilyPlanStep(
      id: step.id,
      title: step.title,
      owner: step.owner,
      status: step.done ? PlanStepStatus.notStarted : PlanStepStatus.completed,
      action: PlanStepAction.toggle,
    );
  }

  @override
  Future<void> resume(String workspaceId, PendingPlan pending) async {}
}
