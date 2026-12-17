import 'package:dio/dio.dart';

import '../../../core/network/api_response.dart';
import '../../../core/network/network_calls_repository.dart';
import '../../authentication/domain/account.dart';
import '../domain/plan_json.dart';
import '../domain/plan_schedule.dart';
import '../domain/project_capacity.dart';
import '../domain/project_detail.dart';
import '../domain/project_plan.dart';
import '../domain/project_reviews.dart';
import '../domain/work_calendar.dart';
import 'project_detail_repository.dart';
import 'project_json.dart';

/// A project over `get-project` and its plan over `get-plan`,
/// `update-plan`, `update-plan-task` and `deliverable-action`. Every save
/// answers with the whole plan, which replaces the one shown.
class LiveProjectDetailRepository implements ProjectDetailRepository {
  const LiveProjectDetailRepository(
    this._network, {
    required this.me,
    this.workspace,
  });

  final NetworkCallsRepository _network;
  final String me;

  /// The workspace whose plans [reviews], [plans] and [leave] read.
  final AccountWorkspace? workspace;

  static String _e(String id) => Uri.encodeComponent(id);

  String get _ws {
    final id = workspace?.id;
    if (id == null) throw const AccountFailure(NetworkFailureType.forbidden);
    return _e(id);
  }

  @override
  Future<ProjectDetail> load(String projectId) async {
    final id = _e(projectId);
    final [project, plan] = await Future.wait([
      _network.get<Object>('/project/get-project/$id/'),
      _network.get<Object>('/project/get-plan/$id/'),
    ]);
    requireAuthorizedResponses([project, plan]);
    return ProjectDetail(
      info: projectInfoFromJson(jsonObject(accountPayload(project))),
      plan: _plan(accountPayload(plan), projectId),
      me: me,
    );
  }

  static ProjectPlan _plan(Object? body, String projectId) {
    final row = jsonObject(body);
    if (row['version'] is! num) {
      throw const AccountFailure(NetworkFailureType.invalidResponse);
    }
    return ProjectPlan.fromJson({'project_id': projectId, ...row});
  }

  /// [current] with the plan a save answered with, or read again when the
  /// answer doesn't hold one.
  Future<ProjectDetail> _saved(ProjectDetail current, Object? body) async =>
      jsonObject(body)['version'] is num
      ? current.withPlan(_plan(body, current.id))
      : load(current.id);

  @override
  Future<ProjectDetail> savePlan(
    ProjectDetail current,
    ProjectPlan next, {
    List<String> fileIds = const [],
  }) async => _saved(
    current,
    accountPayload(
      await _network.put<Object>(
        '/project/update-plan/${_e(current.id)}/',
        data: {
          'base_version': current.plan.version,
          'plan': next.toSave(),
          if (fileIds.isNotEmpty) 'file_ids': fileIds,
        },
      ),
    ),
  );

  @override
  Future<ProjectDetail> saveTask(
    ProjectDetail current,
    PlanTask task, {
    String? log,
  }) async => _saved(
    current,
    accountPayload(
      await _network.put<Object>(
        '/project/update-plan-task/${_e(current.id)}/${_e(task.id)}/',
        data: {
          'base_version': current.plan.version,
          'task': task.ownFields(),
          // The server refuses a longer line.
          'log': log != null && log.length > 500 ? log.substring(0, 500) : log,
        },
      ),
    ),
  );

  @override
  Future<ProjectDetail> act(
    ProjectDetail current,
    String deliverable,
    DeliverableAction action, {
    String? reason,
    String? name,
    ProjectFile? file,
  }) async => _saved(
    current,
    accountPayload(
      await _network.post<Object>(
        '/project/deliverable-action/${_e(current.id)}/${_e(deliverable)}/',
        data: {
          'base_version': current.plan.version,
          'action': action.code,
          'reason': reason,
          'name': name ?? file?.name,
          'file_id': file?.id,
        },
      ),
    ),
  );

  @override
  Future<ProjectFile> upload(String projectId, String path, String name) async {
    final body = jsonObject(
      accountPayload(
        await _network.post<Object>(
          '/project/upload-file/${_e(projectId)}/',
          data: FormData.fromMap({
            'file': await MultipartFile.fromFile(path, filename: name),
          }),
        ),
      ),
    );
    final id = jsonMaybe(body['file_id']), url = jsonMaybe(body['url']);
    if (id == null || url == null) {
      throw const AccountFailure(NetworkFailureType.invalidResponse);
    }
    return (id: id, url: url, name: jsonText(body['file_name'], name));
  }

  @override
  Future<ProjectDetail> runAutomations(
    ProjectDetail current, {
    String? rule,
  }) async => _saved(
    current,
    accountPayload(
      await _network.post<Object>(
        '/project/run-automations/${_e(current.id)}/',
        data: {'rule': rule},
      ),
    ),
  );

  @override
  Future<ProjectDetail> updateProject(
    ProjectDetail current,
    ProjectChange change,
  ) async {
    final body = jsonObject(
      accountPayload(
        await _network.put<Object>(
          '/project/update-project/${_e(current.id)}/',
          data: {
            'name': ?change.name,
            if (change.description case final text?)
              'description': text.isEmpty ? null : text,
            'start_date': ?isoOrNull(change.start),
            'target_date': ?isoOrNull(change.target),
            if (change.confidential case final own?)
              'visibility': own ? 'confidential' : 'public',
            'color': ?change.color,
            'owner_id': ?change.ownerId,
            'alternate_owner_id': ?change.alternateId,
          },
        ),
      ),
    );
    // A new owner changes what I may do, so the rest is read again.
    if (body['id'] == null || change.ownerId != null) return load(current.id);
    return current.withInfo(
      projectInfoFromJson(body).withPeople(current.info.people),
    );
  }

  @override
  Future<List<NamedPlan>> plans() async {
    final [plans, projects] = await _all([
      '/project/list-plans/$_ws/',
      '/project/list-projects/$_ws/',
    ]);
    final names = {
      for (final p in projects) jsonText(p['id']): jsonText(p['name']),
    };
    return [
      for (final row in plans)
        (
          plan: ProjectPlan.fromJson(row),
          name: names[jsonText(row['project_id'])] ?? '',
        ),
    ];
  }

  @override
  Future<List<Leave>> leave() async => [
    for (final l in projectRows(
      accountPayload(await _network.get<Object>('/project/list-leave/$_ws/')),
    ))
      if ((parseDay(l['from'] ?? l['start']), parseDay(l['to'] ?? l['end']))
          case (final from?, final to?))
        (
          person: jsonText(l['person'] ?? l['user'] ?? l['user_id']),
          from: from,
          to: to,
          reason: jsonText(l['why'] ?? l['reason']),
        ),
  ];

  /// Reads lists side by side, a full page of those that have pages.
  Future<List<List<Json>>> _all(List<String> paths) async {
    final responses = await Future.wait([
      for (final path in paths)
        _network.get<Object>(
          path,
          queryParameters: path.contains('list-plans')
              ? null
              : {
                  if (path.contains('list-members')) 'status': 'active',
                  'page_size': 100,
                },
        ),
    ]);
    requireAuthorizedResponses(responses);
    return [for (final r in responses) projectRows(accountPayload(r))];
  }

  /// Read from every plan at once, as the web does. Members name people
  /// the projects don't.
  @override
  Future<List<ProjectReview>> reviews() async {
    final [plans, projects, members] = await _all([
      '/project/list-plans/$_ws/',
      '/project/list-projects/$_ws/',
      '/workspace/list-members/$_ws/',
    ]);
    final byId = {for (final p in projects) jsonText(p['id']): p};
    final names = {
      for (final m in members)
        jsonText(jsonObject(m['user'])['id']): projectPerson(m['user']),
    };
    return newestReviews([
      for (final row in plans)
        if (byId[row['project_id']] case final project?)
          if (projectInfoFromJson(project) case final info)
            ...reviewsWaiting(
              ProjectPlan.fromJson(row),
              project: info.name,
              me: me,
              // The list doesn't say who else manages each project.
              managers: [info.ownerId, ?info.alternateId],
              nameOf: (id) => names[id] ?? info.people[id] ?? id,
            ),
    ]);
  }
}
