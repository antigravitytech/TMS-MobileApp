import '../../../core/network/api_response.dart';
import '../../../core/network/network_calls_repository.dart';
import '../../authentication/domain/account.dart';
import '../../home/data/live_dashboard_data.dart';
import '../../home/data/live_space_projection.dart';
import '../../individual/data/individual_space_repository.dart'
    show spaceAmount;
import '../../specials/domain/special_schedule_draft.dart';
import '../../workspace/domain/local_workspace.dart';
import '../domain/club_attendance_mark.dart';
import 'club_space_repository.dart';

class LiveClubSpaceRepository implements ClubSpaceRepository {
  const LiveClubSpaceRepository(this._network, this._workspace);

  final NetworkCallsRepository _network;
  final AccountWorkspace? _workspace;

  AccountWorkspace _active(String id) {
    final workspace = _workspace;
    if (workspace == null ||
        workspace.id != id ||
        workspace.kind != 'specials' ||
        workspace.subtype != 'club' ||
        workspace.approval != 'approved') {
      throw const AccountFailure(NetworkFailureType.forbidden);
    }
    return workspace;
  }

  LocalWorkspace _project(AccountWorkspace workspace, Object? body) {
    final modules = body is DashboardJson
        ? dashboardRows(body['modules'])
        : const <DashboardJson>[];
    final keys = {
      for (final module in modules)
        if (module['items'] is List) module['key'],
    };
    if (!keys.containsAll(const {
      'sessions',
      'fees',
      'notices',
      'attendance',
    })) {
      throw const AccountFailure(NetworkFailureType.invalidResponse);
    }
    return projectLiveWorkspace(
      LiveHomeData(workspace, {'space': body}, const {}),
    );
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
  Future<LocalWorkspace> add(
    String workspaceId,
    SpecialScheduleDraft draft,
  ) async {
    final date = draft.date;
    if (date == null) throw const AccountFailure(NetworkFailureType.validation);
    return _action(workspaceId, {
      'action': 'add',
      'fields': {
        'title': draft.title,
        'date': date.toIso8601String().split('T').first,
        'time': ?draft.time,
        if (draft.venue.isNotEmpty) 'where': draft.venue,
        if (draft.lead.isNotEmpty) 'lead': draft.lead,
        if (draft.note.isNotEmpty) 'note': draft.note,
      },
    });
  }

  @override
  Future<LocalWorkspace> setHeld(
    String workspaceId,
    String sessionId,
    bool held,
  ) => _action(workspaceId, {
    'action': 'status',
    'item': sessionId,
    'status': held ? 'done' : 'open',
  });

  @override
  Future<LocalWorkspace> remove(String workspaceId, String sessionId) =>
      _action(workspaceId, {'action': 'remove', 'item': sessionId});

  @override
  Future<LocalWorkspace> addFee(
    String workspaceId,
    String member,
    int amount,
  ) => _action(workspaceId, {
    'action': 'add',
    'fields': {'title': member, 'amount': spaceAmount(amount)},
  }, module: 'fees');

  @override
  Future<LocalWorkspace> payFee(String workspaceId, String feeId, int amount) =>
      _action(workspaceId, {
        'action': 'pay',
        'item': feeId,
        'amount': spaceAmount(amount),
      }, module: 'fees');

  @override
  Future<LocalWorkspace> postNotice(String workspaceId, String text) =>
      _action(workspaceId, {
        'action': 'add',
        'fields': {'title': text},
      }, module: 'notices');

  @override
  Future<LocalWorkspace> addAttendee(String workspaceId, String name) =>
      _action(workspaceId, {
        'action': 'add',
        'fields': {'title': name},
      }, module: 'attendance');

  @override
  Future<LocalWorkspace> markAttendance(
    String workspaceId,
    String id,
    ClubAttendanceMark mark,
  ) => _action(workspaceId, {
    'action': 'status',
    'item': id,
    'status': mark.apiValue,
  }, module: 'attendance');

  Future<LocalWorkspace> _action(
    String workspaceId,
    Map<String, Object?> data, {
    String module = 'sessions',
  }) async {
    final workspace = _active(workspaceId);
    final id = Uri.encodeComponent(workspaceId);
    final body = accountPayload(
      await _network.post<Object?>(
        '/home/space-action/$id/',
        data: {'module': module, ...data},
      ),
    );
    return _project(workspace, body);
  }
}
