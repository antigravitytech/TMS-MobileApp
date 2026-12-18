import '../../../core/network/api_response.dart';
import '../../../core/network/network_calls_repository.dart';
import '../../../shared/widgets/tms_member_picker.dart' show TmsMember;
import '../../authentication/domain/account.dart';
import '../../home/data/live_dashboard_data.dart';
import '../../home/data/live_space_projection.dart';
import '../../workspace/domain/local_workspace.dart';
import 'event_board_repository.dart';

String _day(DateTime day) =>
    '${day.year.toString().padLeft(4, '0')}-'
    '${day.month.toString().padLeft(2, '0')}-'
    '${day.day.toString().padLeft(2, '0')}';

/// The event checklist and notices through the Space API
/// (`/home/get-space/` and `/home/space-action/`).
class LiveEventBoardRepository implements EventBoardRepository {
  const LiveEventBoardRepository(this._network, this._workspace);

  final NetworkCallsRepository _network;
  final AccountWorkspace? _workspace;

  AccountWorkspace _active(String id) {
    final workspace = _workspace;
    if (workspace == null ||
        workspace.id != id ||
        workspace.kind != 'specials' ||
        workspace.subtype != 'event' ||
        workspace.approval != 'approved') {
      throw const AccountFailure(NetworkFailureType.forbidden);
    }
    return workspace;
  }

  LocalWorkspace _project(AccountWorkspace workspace, Object? body) {
    final data = LiveHomeData(workspace, {'space': body}, const {});
    final keys = {
      for (final module in data.modules)
        if (module['items'] is List) module['key'],
    };
    if (!keys.contains('prep')) {
      throw const AccountFailure(NetworkFailureType.invalidResponse);
    }
    return projectLiveWorkspace(data);
  }

  @override
  Future<LocalWorkspace> load(String workspaceId) async {
    final workspace = _active(workspaceId);
    final id = Uri.encodeComponent(workspaceId);
    final body = accountPayload(
      await _network.get<Object?>('/home/get-space/$id/'),
    );
    return _project(workspace, body);
  }

  @override
  Future<List<TmsMember>> members(String workspaceId) async {
    _active(workspaceId);
    final id = Uri.encodeComponent(workspaceId);
    final members = <TmsMember>[];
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

  /// The assignee goes as their user id in `owner`, as the web sends it.
  @override
  Future<LocalWorkspace> addTodo(String workspaceId, EventTodo todo) =>
      _action(workspaceId, 'prep', {
        'action': 'add',
        'fields': {
          'title': todo.title,
          'owner': ?todo.owner,
          if (todo.due case final due?) 'due': _day(due),
          if (todo.note.isNotEmpty) 'note': todo.note,
        },
      });

  @override
  Future<LocalWorkspace> setTodoStage(
    String workspaceId,
    String id,
    int stage,
  ) => _action(workspaceId, 'prep', {
    'action': 'status',
    'item': id,
    'status': eventChecklistStatuses[stage],
  });

  @override
  Future<LocalWorkspace> removeTodo(String workspaceId, String id) =>
      _action(workspaceId, 'prep', {'action': 'remove', 'item': id});

  @override
  Future<LocalWorkspace> postNotice(String workspaceId, String text) =>
      _action(workspaceId, 'notices', {
        'action': 'add',
        'fields': {'title': text},
      });

  @override
  Future<LocalWorkspace> removeNotice(String workspaceId, String id) =>
      _action(workspaceId, 'notices', {'action': 'remove', 'item': id});

  Future<LocalWorkspace> _action(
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
