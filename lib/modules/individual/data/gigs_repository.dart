import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/environment.dart';
import '../../../core/network/api_response.dart';
import '../../../core/network/network_calls_repository.dart';
import '../../authentication/domain/account.dart';
import '../../home/application/live_home.dart';
import '../../workspace/application/local_workspaces.dart';
import '../../workspace/domain/local_workspace.dart';
import '../../workspace/domain/workspace_kind.dart';

part 'live_gigs_repository.dart';
part 'mock_gigs_repository.dart';

final gigsRepositoryProvider = Provider<GigsRepository>((ref) {
  if (!ref.watch(environmentProvider).isLive) {
    return MockGigsRepository(
      ref.read(localWorkspacesProvider.notifier),
      // The current copy, so a background reload doesn't hold up a read.
      () async =>
          ref.read(localWorkspacesProvider).value ??
          await ref.read(localWorkspacesProvider.future),
    );
  }
  return LiveGigsRepository(
    ref.watch(networkCallsRepositoryProvider),
    workspace: ref.watch(activeLiveWorkspaceProvider),
  );
});

/// A gig to start from a template. Milestones are due this week, next week
/// and in three weeks.
typedef GigDraft = ({
  String name,
  String description,
  List<String> milestones,
  String client,
});

/// Days from today each template milestone is due.
const gigMilestoneOffsets = [3, 10, 21];

abstract class GigsRepository {
  /// Running gigs, in stored order.
  Future<List<WorkspaceRecord>> gigs(String workspaceId);

  /// Starts a gig and returns it as saved.
  Future<WorkspaceRecord> start(String workspaceId, GigDraft draft);

  /// Saves a gig's details and milestones and returns it as saved. Throws
  /// [GigPartlySaved] when only some of the changes reached the server.
  Future<WorkspaceRecord> save(
    String workspaceId,
    WorkspaceRecord gig,
    GigEdit edit,
  );

  /// Ticks or unticks a milestone and returns the updated gig.
  Future<WorkspaceRecord> toggleMilestone(
    String workspaceId,
    WorkspaceRecord gig,
    String milestone,
  );
}

/// The server completes milestones from their tasks; they can't be ticked.
class MilestoneFromTasks implements Exception {
  const MilestoneFromTasks();
}

/// A milestone in the edit sheet. A null [id] is a new milestone.
typedef GigMilestone = ({String? id, String name, DateTime? due});

/// A gig's editable details, in milestone order.
typedef GigEdit = ({
  String name,
  String description,
  bool atRisk,
  List<GigMilestone> milestones,
});

/// Some changes were saved and others weren't. [gig] is what the server now
/// holds, with any milestones still to add kept in its `missing` field.
class GigPartlySaved implements Exception {
  const GigPartlySaved(this.gig);
  final WorkspaceRecord gig;
}

/// Records [missing] milestones on [gig] so the card can offer to add them.
WorkspaceRecord withMissingMilestones(
  WorkspaceRecord gig,
  List<GigMilestone> missing,
) {
  final fields = {...gig.fields}..remove('missing');
  if (missing.isNotEmpty) {
    fields['missing'] = jsonEncode([
      for (final m in missing)
        {'name': m.name, 'due': m.due?.toIso8601String()},
    ]);
  }
  return gig.copyWith(fields: fields);
}

/// The milestones a partly saved gig still needs.
List<GigMilestone> missingMilestones(WorkspaceRecord gig) {
  final raw = gig.fields['missing'];
  if (raw == null) return const [];
  try {
    return [
      for (final m in (jsonDecode(raw) as List).cast<Map<String, dynamic>>())
        (
          id: null,
          name: m['name'] as String,
          due: DateTime.tryParse(m['due'] as String? ?? ''),
        ),
    ];
  } catch (_) {
    return const [];
  }
}

/// The gig's current milestones, as the edit sheet starts them.
List<GigMilestone> gigMilestones(WorkspaceRecord gig) => [
  for (final (i, name) in gig.todos.keys.indexed)
    (
      id: gig.fields['mid$i'],
      name: name,
      due: DateTime.tryParse(gig.fields['m$i'] ?? ''),
    ),
];
