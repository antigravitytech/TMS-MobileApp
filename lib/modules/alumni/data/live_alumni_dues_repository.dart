import '../../../core/network/api_response.dart';
import '../../../core/network/network_calls_repository.dart';
import '../../authentication/domain/account.dart';
import '../../home/data/live_dashboard_data.dart';
import '../../home/data/live_space_projection.dart';
import '../../individual/data/individual_space_repository.dart'
    show spaceAmount;
import '../domain/alumni_board.dart';
import 'alumni_dues_repository.dart';

class LiveAlumniDuesRepository implements AlumniDuesRepository {
  const LiveAlumniDuesRepository(this._network, this._workspace);

  final NetworkCallsRepository _network;
  final AccountWorkspace? _workspace;

  AccountWorkspace _active(String id) {
    final workspace = _workspace;
    if (workspace == null ||
        workspace.id != id ||
        workspace.kind != 'specials' ||
        workspace.subtype != 'alumni' ||
        workspace.approval != 'approved') {
      throw const AccountFailure(NetworkFailureType.forbidden);
    }
    return workspace;
  }

  AlumniDuesSnapshot _project(AccountWorkspace workspace, Object? body) {
    final data = LiveHomeData(workspace, {'space': body}, const {});
    if (alumniDuesModule(data) == null) {
      throw const AccountFailure(NetworkFailureType.invalidResponse);
    }
    return (
      workspace: projectLiveWorkspace(data),
      target: alumniDuesTarget(data),
      committees: parseAlumniBoard(alumniBoardModule(data)),
    );
  }

  @override
  Future<AlumniDuesSnapshot> load(String workspaceId) async {
    final workspace = _active(workspaceId);
    final id = Uri.encodeComponent(workspaceId);
    final body = accountPayload(
      await _network.get<Object?>('/home/get-space/$id/'),
    );
    return _project(workspace, body);
  }

  @override
  Future<AlumniDuesSnapshot> add(String workspaceId, String name, int kobo) =>
      _action(workspaceId, {
        'action': 'add',
        'fields': {'title': name, 'amount': spaceAmount(kobo)},
      });

  @override
  Future<AlumniDuesSnapshot> pay(String workspaceId, String id, int kobo) =>
      _action(workspaceId, {
        'action': 'pay',
        'item': id,
        'amount': spaceAmount(kobo),
      });

  @override
  Future<AlumniDuesSnapshot> remove(String workspaceId, String id) =>
      _action(workspaceId, {'action': 'remove', 'item': id});

  @override
  Future<AlumniDuesSnapshot> postNotice(String workspaceId, String text) =>
      _action(workspaceId, {
        'action': 'add',
        'fields': {'title': text},
      }, module: 'notices');

  @override
  Future<AlumniDuesSnapshot> createPoll(
    String workspaceId,
    String question,
    List<String> options,
  ) => _action(workspaceId, {
    'action': 'add',
    'fields': {'title': question, 'options': options.join(', ')},
  }, module: 'poll');

  @override
  Future<AlumniDuesSnapshot> vote(String workspaceId, int option) => _action(
    workspaceId,
    {'action': 'vote', 'option': option},
    module: 'poll',
  );

  @override
  Future<AlumniDuesSnapshot> addCommittee(String workspaceId, String name) =>
      _action(workspaceId, {
        'action': 'add',
        'fields': {'title': name},
      }, module: 'committees');

  @override
  Future<AlumniDuesSnapshot> setCommitteeMembers(
    String workspaceId,
    String column,
    String? lead,
    List<String> userIds,
  ) => _action(workspaceId, {
    'action': 'members',
    'column': column,
    'lead': lead,
    'user_ids': userIds,
  }, module: 'committees');

  @override
  Future<AlumniDuesSnapshot> removeCard(
    String workspaceId,
    String column,
    int index,
  ) => _action(workspaceId, {
    'action': 'remove_card',
    'column': column,
    'index': index,
  }, module: 'committees');

  @override
  Future<AlumniDuesSnapshot> removeCommittee(
    String workspaceId,
    String column,
  ) => _action(workspaceId, {
    'action': 'remove_column',
    'column': column,
  }, module: 'committees');

  @override
  Future<AlumniDuesSnapshot> addClassmate(String workspaceId, String name) =>
      _action(workspaceId, {
        'action': 'add',
        'fields': {'title': name},
      }, module: 'directory');

  @override
  Future<AlumniDuesSnapshot> setActivity(
    String workspaceId,
    String id,
    AlumniActivity activity,
  ) => _action(workspaceId, {
    'action': 'status',
    'item': id,
    'status': activity.apiValue,
  }, module: 'directory');

  @override
  Future<AlumniDuesSnapshot> removeClassmate(String workspaceId, String id) =>
      _action(workspaceId, {
        'action': 'remove',
        'item': id,
      }, module: 'directory');

  @override
  Future<List<AlumniMember>> members(String workspaceId) async {
    _active(workspaceId);
    final id = Uri.encodeComponent(workspaceId);
    final members = <AlumniMember>[];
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
        members.add((
          id: userId,
          name: name.isEmpty ? dashboardText(user['email'], userId) : name,
        ));
      }
      if (page >= dashboardInteger(body['total_pages'] ?? page)) {
        return members;
      }
    }
  }

  Future<AlumniDuesSnapshot> _action(
    String workspaceId,
    Map<String, Object?> payload, {
    String module = 'dues',
  }) async {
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
