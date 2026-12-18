import '../../../core/network/api_response.dart';
import '../../../core/network/network_calls_repository.dart';
import '../../authentication/domain/account.dart';
import '../../home/data/live_dashboard_data.dart';
import '../../home/data/live_space_projection.dart';
import '../../individual/data/individual_space_repository.dart'
    show spaceAmount;
import '../domain/alumni_board.dart';
import 'alumni_dues_repository.dart';

String _day(DateTime day) =>
    '${day.year.toString().padLeft(4, '0')}-'
    '${day.month.toString().padLeft(2, '0')}-'
    '${day.day.toString().padLeft(2, '0')}';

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

  /// One row per member, linked through `member` so the web shows their
  /// avatar; `title` carries their name for clients that don't resolve it.
  @override
  Future<AlumniDuesSnapshot> add(
    String workspaceId,
    AlumniMember member,
    AlumniPledge pledge,
  ) => _action(workspaceId, {
    'action': 'add',
    'fields': {
      'title': member.name,
      'member': member.id,
      'amount': spaceAmount(pledge.amount),
      'paid': spaceAmount(pledge.paid),
      if (pledge.due case final due?) 'due': _day(due),
      if (pledge.note.isNotEmpty) 'note': pledge.note,
    },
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
  Future<AlumniDuesSnapshot> removeNotice(String workspaceId, String id) =>
      _action(workspaceId, {'action': 'remove', 'item': id}, module: 'notices');

  /// Sends the lead and members with the new column, as the web does.
  @override
  Future<AlumniDuesSnapshot> addCommittee(
    String workspaceId,
    String name, {
    String? lead,
    List<String> members = const [],
  }) => _action(workspaceId, {
    'action': 'add',
    'fields': {
      'title': name,
      'lead': ?lead,
      if (members.isNotEmpty) 'members': members.join(','),
    },
  }, module: 'committees');

  @override
  Future<AlumniDuesSnapshot> addTodo(
    String workspaceId,
    String column,
    String title,
  ) => _action(workspaceId, {
    'action': 'add',
    'fields': {'title': title, 'column': column},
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
