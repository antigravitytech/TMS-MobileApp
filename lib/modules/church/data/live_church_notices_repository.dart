import '../../../core/network/api_response.dart';
import '../../../core/network/network_calls_repository.dart';
import '../../authentication/domain/account.dart';
import '../../home/data/live_dashboard_data.dart';
import '../../home/data/live_space_projection.dart';
import '../../workspace/domain/local_workspace.dart';
import '../../workspace/domain/workspace_kind.dart';
import 'church_notices_repository.dart';

class LiveChurchNoticesRepository implements ChurchNoticesRepository {
  const LiveChurchNoticesRepository(this._network, this._workspace);

  final NetworkCallsRepository _network;
  final AccountWorkspace? _workspace;

  AccountWorkspace _active(String id) {
    final workspace = _workspace;
    if (workspace == null ||
        workspace.id != id ||
        workspace.kind != 'specials' ||
        workspace.subtype != 'church' ||
        workspace.approval != 'approved') {
      throw const AccountFailure(NetworkFailureType.forbidden);
    }
    return workspace;
  }

  List<WorkspaceRecord> _notices(AccountWorkspace workspace, Object? body) {
    if (body is! DashboardJson || body['modules'] is! List) {
      throw const AccountFailure(NetworkFailureType.invalidResponse);
    }
    final now = DateTime.now();
    return projectLiveWorkspace(
        LiveHomeData(workspace, {'space': body}, const {}),
      ).items(WorkspaceSection.notices).toList()
      ..sort((a, b) => (b.date ?? now).compareTo(a.date ?? now));
  }

  @override
  Future<List<WorkspaceRecord>> load(String workspaceId) async {
    final workspace = _active(workspaceId);
    final id = Uri.encodeComponent(workspaceId);
    return _notices(
      workspace,
      accountPayload(await _network.get<Object?>('/home/get-space/$id/')),
    );
  }

  Future<List<WorkspaceRecord>> _action(
    String workspaceId,
    Map<String, Object?> data,
  ) async {
    final workspace = _active(workspaceId);
    final id = Uri.encodeComponent(workspaceId);
    return _notices(
      workspace,
      accountPayload(
        await _network.post<Object?>(
          '/home/space-action/$id/',
          data: {'module': 'notices', ...data},
        ),
      ),
    );
  }

  @override
  Future<List<WorkspaceRecord>> post(String workspaceId, String text) =>
      _action(workspaceId, {
        'action': 'add',
        'fields': {'title': text},
      });

  @override
  Future<List<WorkspaceRecord>> remove(String workspaceId, String id) =>
      _action(workspaceId, {'action': 'remove', 'item': id});
}
