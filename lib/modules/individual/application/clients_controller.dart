import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/environment.dart';
import '../../workspace/application/local_workspaces.dart';
import '../../workspace/application/workspace_writer.dart';
import '../../workspace/domain/local_workspace.dart';
import '../../workspace/domain/workspace_kind.dart';
import '../domain/client_stage.dart';
import 'individual_space.dart';

export '../domain/client_stage.dart';

enum ClientChange { saved, unavailable, failed, busy }

class ClientsState {
  const ClientsState({
    required this.proposals,
    this.filter = 'all',
    this.saving = false,
  });
  final bool proposals;
  final String filter;
  final bool saving;
  ClientsState copyWith({bool? proposals, String? filter, bool? saving}) =>
      ClientsState(
        proposals: proposals ?? this.proposals,
        filter: filter ?? this.filter,
        saving: saving ?? this.saving,
      );
}

/// Records for one tab of the Clients screen.
final clientRecordsProvider = Provider.autoDispose
    .family<List<WorkspaceRecord>, (String, WorkspaceSection)>((ref, args) {
      final space = ref.watch(individualSpaceProvider(args.$1)).value;
      return space?.items(args.$2).toList() ?? const [];
    });

final clientsControllerProvider = NotifierProvider.autoDispose
    .family<ClientsController, ClientsState, (String, bool)>(
      ClientsController.new,
    );

class ClientsController extends Notifier<ClientsState> {
  ClientsController(this.args);

  /// Workspace id and whether the screen opened on Proposals.
  final (String, bool) args;

  @override
  ClientsState build() => ClientsState(proposals: args.$2);

  LocalWorkspaces get _directory => ref.read(localWorkspacesProvider.notifier);
  bool get _live => ref.read(environmentProvider).isLive;
  IndividualSpace get _space =>
      ref.read(individualSpaceProvider(args.$1).notifier);

  void tab(bool proposals) =>
      state = state.copyWith(proposals: proposals, filter: 'all');
  void filter(String value) => state = state.copyWith(filter: value);

  Future<ClientChange> setStage(WorkspaceRecord record, String stage) =>
      _change(() async {
        if (_live) {
          final status = clientStageStatus[stage];
          if (record.section != WorkspaceSection.clients || status == null) {
            throw const WorkspaceChangeUnavailable();
          }
          await _space.setStatus(record, status);
          return;
        }
        await _directory.updateRecord(
          args.$1,
          record.id,
          (r) => r.copyWith(
            fields: {...r.fields, 'stage': stage},
            status: r.section == WorkspaceSection.proposals
                ? switch (stage) {
                    'accepted' => WorkspaceStatus.done,
                    'sent' => WorkspaceStatus.inProgress,
                    _ => WorkspaceStatus.todo,
                  }
                : r.status,
          ),
        );
      });

  Future<ClientChange> save(WorkspaceRecord record, Iterable<String> others) =>
      _change(() async {
        if (!_live) {
          await _directory.saveRecord(args.$1, record, alsoAssignTo: others);
        } else if (record.section == WorkspaceSection.clients &&
            record.id.isEmpty &&
            others.isEmpty) {
          await _space.add(record);
        } else {
          throw const WorkspaceChangeUnavailable();
        }
      });

  Future<ClientChange> _change(Future<void> Function() action) async {
    if (state.saving) return ClientChange.busy;
    state = state.copyWith(saving: true);
    try {
      await action();
      return ClientChange.saved;
    } on WorkspaceChangeUnavailable {
      return ClientChange.unavailable;
    } on Exception {
      return ClientChange.failed;
    } finally {
      if (ref.mounted) state = state.copyWith(saving: false);
    }
  }
}
