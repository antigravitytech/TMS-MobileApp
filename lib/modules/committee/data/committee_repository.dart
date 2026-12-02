import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/network_calls_repository.dart';
import '../../home/application/live_home.dart';
import '../../workspace/domain/local_workspace.dart';
import '../../workspace/domain/workspace_kind.dart';
import 'live_committee_repository.dart';

final committeeRepositoryProvider = Provider<CommitteeRepository>(
  (ref) => LiveCommitteeRepository(
    ref.watch(networkCallsRepositoryProvider),
    ref.watch(activeLiveWorkspaceProvider),
  ),
);

class CommitteeDraft {
  const CommitteeDraft({
    required this.section,
    required this.title,
    this.date,
    this.time,
    this.venue = '',
    this.owner = '',
    this.note = '',
  });

  final WorkspaceSection section;
  final String title, venue, owner, note;
  final DateTime? date;
  final String? time;
}

abstract interface class CommitteeRepository {
  Future<LocalWorkspace> load(String workspaceId);

  Future<LocalWorkspace> add(String workspaceId, CommitteeDraft draft);

  Future<LocalWorkspace> setStatus(
    String workspaceId,
    WorkspaceRecord record,
    WorkspaceStatus status,
  );

  Future<LocalWorkspace> remove(String workspaceId, WorkspaceRecord record);

  Future<LocalWorkspace> postMinutes(String workspaceId, String text);

  Future<LocalWorkspace> createDecision(
    String workspaceId,
    String question,
    List<String> options,
  );

  Future<LocalWorkspace> vote(String workspaceId, int option);
}
