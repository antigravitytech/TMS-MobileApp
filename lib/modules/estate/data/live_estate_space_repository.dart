import '../../../core/network/api_response.dart';
import '../../../core/network/network_calls_repository.dart';
import '../../authentication/domain/account.dart';
import '../../home/data/live_dashboard_data.dart';
import '../../home/data/live_space_projection.dart';
import '../../individual/data/individual_space_repository.dart'
    show spaceAmount;
import 'estate_space_repository.dart';

String _day(DateTime day) =>
    '${day.year.toString().padLeft(4, '0')}-'
    '${day.month.toString().padLeft(2, '0')}-'
    '${day.day.toString().padLeft(2, '0')}';

/// Estate levies, facility issues and notices through the Space API
/// (`/home/get-space/` and `/home/space-action/`). The poll uses `/poll/`.
class LiveEstateSpaceRepository implements EstateSpaceRepository {
  const LiveEstateSpaceRepository(this._network, this._workspace);

  final NetworkCallsRepository _network;
  final AccountWorkspace? _workspace;

  AccountWorkspace _active(String id) {
    final workspace = _workspace;
    if (workspace == null ||
        workspace.id != id ||
        workspace.kind != 'specials' ||
        workspace.subtype != 'estate' ||
        workspace.approval != 'approved') {
      throw const AccountFailure(NetworkFailureType.forbidden);
    }
    return workspace;
  }

  EstateSnapshot _project(AccountWorkspace workspace, Object? body) {
    final data = LiveHomeData(workspace, {'space': body}, const {});
    final keys = {
      for (final module in data.modules)
        if (module['items'] is List) module['key'],
    };
    if (!keys.containsAll(const {'levies', 'issues'})) {
      throw const AccountFailure(NetworkFailureType.invalidResponse);
    }
    return (
      workspace: projectLiveWorkspace(data),
      target: estateLevyTarget(data),
    );
  }

  @override
  Future<EstateSnapshot> load(String workspaceId) async {
    final workspace = _active(workspaceId);
    final id = Uri.encodeComponent(workspaceId);
    final body = accountPayload(
      await _network.get<Object?>('/home/get-space/$id/'),
    );
    return _project(workspace, body);
  }

  @override
  Future<List<EstateResident>> members(String workspaceId) async {
    _active(workspaceId);
    final id = Uri.encodeComponent(workspaceId);
    final members = <EstateResident>[];
    for (var page = 1; ; page++) {
      final body = accountPayload(
        await _network.get<Object?>(
          '/workspace/list-members/$id/',
          queryParameters: {'status': 'active', 'page': page, 'page_size': 100},
        ),
      );
      if (body is! DashboardJson || body['items'] is! List) {
        throw const AccountFailure(NetworkFailureType.invalidResponse);
      }
      for (final row in dashboardRows(body['items'])) {
        final user = dashboardObject(row['user']);
        final userId = dashboardText(user['id']);
        if (userId.isEmpty) continue;
        final name = [
          dashboardText(user['first_name']),
          dashboardText(user['last_name']),
        ].where((part) => part.isNotEmpty).join(' ');
        final email = dashboardText(user['email']);
        members.add((
          id: userId,
          name: name.isEmpty ? (email.isEmpty ? userId : email) : name,
          detail: dashboardText(row['job_title'], email),
          photo: dashboardPhoto(user),
        ));
      }
      if (page >= dashboardInteger(body['total_pages'] ?? page)) {
        return members;
      }
    }
  }

  /// One row per resident, linked through `member` as the docs describe.
  @override
  Future<EstateSnapshot> addLevy(
    String workspaceId,
    EstateResident resident,
    EstateLevy levy,
  ) => _action(workspaceId, 'levies', {
    'action': 'add',
    'fields': {
      'title': resident.name,
      'member': resident.id,
      'amount': spaceAmount(levy.amount),
      'paid': spaceAmount(levy.paid),
      if (levy.due case final due?) 'due': _day(due),
      if (levy.note.isNotEmpty) 'note': levy.note,
    },
  });

  @override
  Future<EstateSnapshot> payLevy(String workspaceId, String id, int kobo) =>
      _action(workspaceId, 'levies', {
        'action': 'pay',
        'item': id,
        'amount': spaceAmount(kobo),
      });

  @override
  Future<EstateSnapshot> removeLevy(String workspaceId, String id) =>
      _action(workspaceId, 'levies', {'action': 'remove', 'item': id});

  /// The assignee goes as their user id in `owner`, as the web sends it.
  @override
  Future<EstateSnapshot> addIssue(String workspaceId, EstateIssue issue) =>
      _action(workspaceId, 'issues', {
        'action': 'add',
        'fields': {
          'title': issue.title,
          'owner': ?issue.owner,
          if (issue.due case final due?) 'due': _day(due),
          if (issue.note.isNotEmpty) 'note': issue.note,
        },
      });

  @override
  Future<EstateSnapshot> setIssueStage(
    String workspaceId,
    String id,
    int stage,
  ) => _action(workspaceId, 'issues', {
    'action': 'status',
    'item': id,
    'status': estateIssueStatuses[stage],
  });

  @override
  Future<EstateSnapshot> removeIssue(String workspaceId, String id) =>
      _action(workspaceId, 'issues', {'action': 'remove', 'item': id});

  @override
  Future<EstateSnapshot> postNotice(String workspaceId, String text) =>
      _action(workspaceId, 'notices', {
        'action': 'add',
        'fields': {'title': text},
      });

  @override
  Future<EstateSnapshot> removeNotice(String workspaceId, String id) =>
      _action(workspaceId, 'notices', {'action': 'remove', 'item': id});

  Future<EstateSnapshot> _action(
    String workspaceId,
    String module,
    Map<String, Object?> payload,
  ) async {
    final workspace = _active(workspaceId);
    final id = Uri.encodeComponent(workspaceId);
    final body = accountPayload(
      await _network.post<Object?>(
        '/home/space-action/$id/',
        data: {'module': module, ...payload},
      ),
    );
    return _project(workspace, body);
  }
}
