import 'dart:async';

import '../../../core/network/api_response.dart';
import '../../../core/network/network_calls_repository.dart';
import '../../authentication/domain/account.dart';
import '../domain/family_plan.dart';
import '../domain/family_plan_schedule.dart';
import 'family_plans_repository.dart';
import 'plan_recovery_store.dart';

part 'family_plan_response.dart';

typedef _Json = Map<String, dynamic>;

class LiveFamilyPlansRepository implements FamilyPlansRepository {
  LiveFamilyPlansRepository(
    this._network, {
    required this.workspace,
    required this.accountId,
    required this.recovery,
    this.isCurrent,
  });

  final NetworkCallsRepository _network;
  final AccountWorkspace? workspace;
  final PlanRecoveryStore recovery;
  final bool Function()? isCurrent;

  @override
  final String? accountId;
  @override
  bool get isLive => true;

  PendingPlan? _pending;
  bool _saving = false;

  String _family(String id) {
    _verifySession();
    if (workspace?.id != id ||
        workspace?.kind != 'family' ||
        accountId == null ||
        workspace?.approval != 'approved') {
      throw const AccountFailure(NetworkFailureType.forbidden);
    }
    return Uri.encodeComponent(id);
  }

  void _verifySession() {
    if (isCurrent?.call() == false) {
      throw const AccountFailure(NetworkFailureType.forbidden);
    }
  }

  Future<_Json> _get(String path) async {
    _verifySession();
    return accountPayload(await _network.get<_Json>(path));
  }

  Future<Object?> _post(String path, [Object? data]) async {
    _verifySession();
    return accountPayload(await _network.post<Object?>(path, data: data));
  }

  Future<List<_Json>> _all(
    String path, [
    Map<String, Object?> filters = const {},
  ]) async {
    final rows = <_Json>[];
    var page = 1;
    while (true) {
      _verifySession();
      final body = accountPayload(
        await _network.get<_Json>(
          path,
          queryParameters: {...filters, 'page_size': 100, 'page': page},
        ),
      );
      rows.addAll((body['items'] as List).cast<_Json>());
      if (page >= (body['total_pages'] as int? ?? page)) return rows;
      page++;
    }
  }

  Future<List<_Json>> _tasks(String workspace, {String? projectId}) => _all(
    '/task/list-tasks/$workspace/',
    {'scope': 'all', 'type': 'project', 'project_id': ?projectId},
  );

  @override
  Future<FamilyPlans> load(String workspaceId) => _parse(() async {
    final ws = _family(workspaceId);
    final members = _all('/workspace/list-members/$ws/', {'status': 'active'});
    final projects = _all('/project/list-projects/$ws/');
    final pending = _pending == null ? recovery.load() : Future.value(_pending);
    final (rows, people, saved) = await (projects, members, pending).wait;
    if (rows.isEmpty) {
      return (plans: <FamilyPlan>[], members: _members(people), pending: saved);
    }

    final (details, tasks) = await (
      Future.wait([
        for (final row in rows)
          _get(
            '/project/get-project/${Uri.encodeComponent(row['id'] as String)}/',
          ),
      ]),
      _tasks(ws),
    ).wait;
    final byProject = <String, List<_Json>>{};
    for (final task in tasks) {
      final id = _relationId(task, 'project');
      if (id != null) (byProject[id] ??= []).add(task);
    }
    return (
      plans: [
        for (final project in details)
          _plan(project, byProject[project['id']] ?? []),
      ],
      members: _members(people),
      pending: saved,
    );
  });

  @override
  Future<void> create(String workspaceId, PlanDraft draft) => _save(() async {
    final ws = _family(workspaceId);
    if (draft.steps.isEmpty || draft.title.trim().isEmpty) {
      throw const AccountFailure(NetworkFailureType.validation);
    }
    final people = draft.members.map((member) => member.id).toList();
    final owners = [for (final step in draft.steps) ?step.owner];
    final other = {
      ...people,
      ...owners,
    }.where((id) => id != accountId).firstOrNull;
    if (other == null || people.isEmpty) throw const PlanNeedsReviewer();
    if (_pending != null || await recovery.load() != null) {
      throw const AccountFailure(NetworkFailureType.conflict);
    }
    final pending = familyPlanSchedule(draft);
    final project =
        await _post('/project/create-project/$ws/', {
              'name': draft.title.trim(),
              'target_date': pending.dueDate,
              'member_ids': {
                ...people,
                ...owners,
              }.where((id) => id != accountId).toList(),
              if (pending.steps.any((step) => step.assignee == accountId) ||
                  people.contains(accountId))
                'alternate_owner_id': other,
            })
            as _Json;
    final saved = (
      projectId: project['id'] as String,
      dueDate: project['target_date'] as String? ?? pending.dueDate,
      steps: pending.steps,
    );
    _pending = saved;
    await recovery.save(saved);
    await _finish(ws, saved, const [], const []);
  });

  @override
  Future<void> resume(String workspaceId, PendingPlan pending) =>
      _save(() async {
        final ws = _family(workspaceId);
        final saved = _pending ?? await recovery.load();
        if (saved?.projectId != pending.projectId) {
          throw const AccountFailure(NetworkFailureType.conflict);
        }
        final project = Uri.encodeComponent(pending.projectId);
        final (detail, tasks) = await (
          _get('/project/get-project/$project/'),
          _tasks(ws, projectId: pending.projectId),
        ).wait;
        await recovery.save(saved!);
        await _finish(ws, saved, _milestones(detail), tasks);
      });

  Future<void> _finish(
    String workspace,
    PendingPlan pending,
    List<_Json> milestones,
    List<_Json> tasks,
  ) async {
    final project = Uri.encodeComponent(pending.projectId);
    final made = <int, String>{};
    for (final step in pending.steps) {
      final milestoneId = made[step.position] ??= await _milestone(
        project,
        pending,
        step,
        milestones,
      );
      if (tasks.any(
        (task) =>
            _relationId(task, 'milestone') == milestoneId &&
            _relationId(task, 'assignee') == step.assignee &&
            task['title'] == step.title,
      )) {
        continue;
      }
      final created = await _post('/task/create-task/$workspace/', {
        'title': step.title,
        'type': 'project',
        'project_id': pending.projectId,
        'milestone_id': milestoneId,
        'assignee_ids': [step.assignee],
        'due_date': step.due,
      });
      if (created is! List ||
          created.length != 1 ||
          created.single is! _Json ||
          created.single['id'] is! String) {
        throw const AccountFailure(NetworkFailureType.invalidResponse);
      }
    }
    await recovery.clear();
    _pending = null;
  }

  /// The milestone [step] sits under: an existing one at its position and
  /// name, or a new one due with the last of its steps.
  Future<String> _milestone(
    String project,
    PendingPlan pending,
    PendingStep step,
    List<_Json> milestones,
  ) async {
    final existing = milestones
        .where(
          (row) =>
              row['position'] == step.position && row['name'] == step.milestone,
        )
        .firstOrNull;
    if (existing != null) return existing['id'] as String;
    final due = pending.steps
        .where((s) => s.position == step.position)
        .map((s) => s.due)
        .reduce((a, b) => a.compareTo(b) >= 0 ? a : b);
    final created =
        await _post('/project/create-milestone/$project/', {
              'name': step.milestone,
              'due_date': due,
              'position': step.position,
            })
            as _Json;
    return created['id'] as String;
  }

  @override
  Future<FamilyPlanStep> act(
    String workspaceId,
    FamilyPlan plan,
    FamilyPlanStep step,
  ) => _parse(() async {
    _family(workspaceId);
    final action = step.action;
    if (action == null || action.endpoint == null) {
      throw const AccountFailure(NetworkFailureType.forbidden);
    }
    final response = await _post(
      '/task/${action.endpoint}/${Uri.encodeComponent(step.id)}/',
      switch (action) {
        PlanStepAction.submit => const {'note': ''},
        PlanStepAction.approve => const {'comment': ''},
        _ => null,
      },
    );
    return _task(response as _Json);
  });

  Future<void> _save(Future<void> Function() write) async {
    if (_saving) throw const AccountFailure(NetworkFailureType.conflict);
    _saving = true;
    try {
      await _parse(write);
    } finally {
      _saving = false;
    }
  }

  Future<T> _parse<T>(Future<T> Function() read) async {
    try {
      return await read();
    } on ParallelWaitError catch (error) {
      final failures = switch (error.errors) {
        (AsyncError? a, AsyncError? b) => [a?.error, b?.error],
        (AsyncError? a, AsyncError? b, AsyncError? c) => [
          a?.error,
          b?.error,
          c?.error,
        ],
        _ => const [],
      }.whereType<AccountFailure>().toList();
      final unauthorized = failures
          .where((f) => f.type == NetworkFailureType.unauthorized)
          .firstOrNull;
      if (unauthorized != null) throw unauthorized;
      if (failures.isNotEmpty) throw failures.first;
      throw const AccountFailure(NetworkFailureType.invalidResponse);
    } on TypeError {
      throw const AccountFailure(NetworkFailureType.invalidResponse);
    } on FormatException {
      throw const AccountFailure(NetworkFailureType.invalidResponse);
    }
  }
}
