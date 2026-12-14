import '../../../core/network/api_response.dart';
import '../../../core/network/network_calls_repository.dart';
import '../../../shared/widgets/tms_member_picker.dart' show TmsMember;
import '../../authentication/domain/account.dart';
import '../../home/data/live_dashboard_data.dart';
import '../../home/data/live_space_projection.dart';
import '../../specials/data/space_members.dart';
import '../../workspace/domain/local_workspace.dart';
import '../../workspace/domain/workspace_kind.dart';
import 'committee_repository.dart';

class LiveCommitteeRepository implements CommitteeRepository {
  const LiveCommitteeRepository(this._network, this._workspace);

  final NetworkCallsRepository _network;
  final AccountWorkspace? _workspace;

  AccountWorkspace _active(String id) {
    final workspace = _workspace;
    if (workspace == null ||
        workspace.id != id ||
        workspace.approval != 'approved' ||
        workspace.kind != 'specials' ||
        workspace.subtype != 'committee') {
      throw const AccountFailure(NetworkFailureType.forbidden);
    }
    return workspace;
  }

  LocalWorkspace _project(AccountWorkspace workspace, Object? body) {
    if (body is! DashboardJson || body['modules'] is! List) {
      throw const AccountFailure(NetworkFailureType.invalidResponse);
    }
    final modules = dashboardRows(body['modules']);
    for (final section in liveWorkspaceSections[WorkspaceKind.committee]!) {
      if (!modules.any((module) {
        if (module['key'] != section.name) return false;
        if (section == WorkspaceSection.decisions) {
          return dashboardText(module['question']).isEmpty ||
              module['options'] is List;
        }
        return module['items'] is List;
      })) {
        throw const AccountFailure(NetworkFailureType.invalidResponse);
      }
    }
    return projectLiveWorkspace(
      LiveHomeData(workspace, {'space': body}, const {}),
    );
  }

  @override
  Future<List<TmsMember>> members(String workspaceId) {
    _active(workspaceId);
    return loadSpaceMembers(_network, workspaceId);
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

  Future<LocalWorkspace> _action(
    String workspaceId,
    WorkspaceSection section,
    Map<String, Object?> data,
  ) async {
    final workspace = _active(workspaceId);
    if (!liveWorkspaceSections[WorkspaceKind.committee]!.contains(section)) {
      throw const AccountFailure(NetworkFailureType.forbidden);
    }
    final id = Uri.encodeComponent(workspaceId);
    final body = accountPayload(
      await _network.post<Object?>(
        '/home/space-action/$id/',
        data: {'module': section.name, ...data},
      ),
    );
    return _project(workspace, body);
  }

  @override
  Future<LocalWorkspace> add(String workspaceId, CommitteeDraft draft) =>
      _action(workspaceId, draft.section, {
        'action': 'add',
        'fields': {
          'title': draft.title,
          if (draft.date case final date?)
            (draft.section == WorkspaceSection.meetings ? 'date' : 'due'): date
                .toIso8601String()
                .split('T')
                .first,
          'time': ?draft.time,
          if (draft.venue.isNotEmpty) 'where': draft.venue,
          // The web's schedule dialog calls the chair `lead`; checklist
          // owners go as the member's user id.
          if (draft.owner.isNotEmpty)
            (draft.section == WorkspaceSection.meetings ? 'lead' : 'owner'):
                draft.owner,
          if (draft.note.isNotEmpty) 'note': draft.note,
        },
      });

  @override
  Future<LocalWorkspace> setStatus(
    String workspaceId,
    WorkspaceRecord record,
    WorkspaceStatus status,
  ) => _action(workspaceId, record.section, {
    'action': 'status',
    'item': record.id,
    'status': switch (status) {
      WorkspaceStatus.inProgress => 'doing',
      WorkspaceStatus.done => 'done',
      _ => 'open',
    },
  });

  @override
  Future<LocalWorkspace> remove(String workspaceId, WorkspaceRecord record) =>
      _action(workspaceId, record.section, {
        'action': 'remove',
        'item': record.id,
      });
  @override
  Future<LocalWorkspace> postMinutes(String workspaceId, String text) =>
      _action(workspaceId, WorkspaceSection.minutes, {
        'action': 'add',
        'fields': {'title': text},
      });
}
