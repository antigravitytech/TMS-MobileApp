import '../../../core/network/api_response.dart';
import '../../../core/network/network_calls_repository.dart';
import '../../authentication/domain/account.dart';
import '../../home/data/live_dashboard_data.dart';
import '../../home/data/live_space_projection.dart';
import '../../individual/data/individual_space_repository.dart'
    show spaceAmount;
import 'estate_space_repository.dart';

/// Estate levies, facility issues, notices and the poll through the Space
/// API (`/home/get-space/` and `/home/space-action/`).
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
  Future<EstateSnapshot> addLevy(String workspaceId, String house, int kobo) =>
      _action(workspaceId, 'levies', {
        'action': 'add',
        'fields': {'title': house, 'amount': spaceAmount(kobo)},
      });

  @override
  Future<EstateSnapshot> payLevy(String workspaceId, String id, int kobo) =>
      _action(workspaceId, 'levies', {
        'action': 'pay',
        'item': id,
        'amount': spaceAmount(kobo),
      });

  @override
  Future<EstateSnapshot> addIssue(String workspaceId, String title) =>
      _action(workspaceId, 'issues', {
        'action': 'add',
        'fields': {'title': title},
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
  Future<EstateSnapshot> createPoll(
    String workspaceId,
    String question,
    List<String> options,
  ) => _action(workspaceId, 'poll', {
    'action': 'add',
    'fields': {'title': question, 'options': options.join(', ')},
  });

  @override
  Future<EstateSnapshot> vote(String workspaceId, int option) =>
      _action(workspaceId, 'poll', {'action': 'vote', 'option': option});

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
