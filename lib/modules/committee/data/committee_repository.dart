import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/network_calls_repository.dart';
import '../../../shared/widgets/tms_member_picker.dart' show TmsMember;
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

/// A meeting or action item, as the web's add dialogs send it. [owner] is
/// the action item's assignee (a member's user id) or the meeting's chair.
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

  /// Active members, for the action item owner picker.
  Future<List<TmsMember>> members(String workspaceId);

  Future<LocalWorkspace> add(String workspaceId, CommitteeDraft draft);

  Future<LocalWorkspace> setStatus(
    String workspaceId,
    WorkspaceRecord record,
    WorkspaceStatus status,
  );

  Future<LocalWorkspace> remove(String workspaceId, WorkspaceRecord record);

  Future<LocalWorkspace> postMinutes(String workspaceId, String text);
}
