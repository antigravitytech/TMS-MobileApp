import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/environment.dart';
import '../../../core/network/network_calls_repository.dart';
import '../../authentication/application/account_session.dart';
import '../../home/application/live_home.dart' show activeLiveWorkspaceProvider;
import '../../workspace/application/local_workspaces.dart';
import '../../workspace/application/workspace_preview.dart';
import '../../workspace/domain/local_workspace.dart';
import '../../workspace/domain/workspace_kind.dart';
import '../domain/project.dart';
import '../domain/project_plan.dart';
import '../domain/project_reviews.dart';
import '../domain/project_rules.dart';
import 'live_project_detail_repository.dart';
import 'mock_project_detail_repository.dart';
import 'projects_repository.dart';

/// Preview plan edits, kept for the app session.
final mockProjectPlansProvider = Provider<Map<String, ProjectDetail>>(
  (_) => {},
);

final projectDetailRepositoryProvider = Provider<ProjectDetailRepository>((
  ref,
) {
  if (ref.watch(environmentProvider).isLive) {
    return LiveProjectDetailRepository(
      ref.watch(networkCallsRepositoryProvider),
      me: ref.watch(accountSessionProvider.select((a) => a?.id)) ?? '',
      workspace: ref.watch(activeLiveWorkspaceProvider),
    );
  }
  final preview = ref.read(workspacePreviewProvider);
  final me = '${preview.firstName} ${preview.lastName}';
  return MockProjectDetailRepository(
    ref.watch(projectsRepositoryProvider),
    me: me,
    store: ref.watch(mockProjectPlansProvider),
    // An Individual workspace's gigs are kept on the device; each opens
    // with a preview plan of its own.
    extra: (id) {
      final spaces = ref.read(localWorkspacesProvider).value?.workspaces;
      for (final gig in [
        for (final space in spaces ?? const <LocalWorkspace>[])
          ...space.items(WorkspaceSection.gigs),
      ]) {
        if (gig.id != id) continue;
        return ProjectItem(
          id: gig.id,
          name: gig.title,
          owner: me,
          mode: 'Simple',
          health: gig.fields['health'] == 'risk'
              ? ProjectHealth.atRisk
              : ProjectHealth.onTrack,
        );
      }
      return null;
    },
  );
});

/// One project with its plan.
abstract class ProjectDetailRepository {
  Future<ProjectDetail> load(String projectId);

  /// Deliverables across the workspace waiting for me to review.
  Future<List<ProjectReview>> reviews();

  /// Saves [next], a change made to [previous]. Throws a conflict failure
  /// when someone else saved the plan first.
  Future<ProjectDetail> save(ProjectDetail previous, ProjectDetail next);

  /// Submits, accepts or returns deliverable [d], or adds evidence to it.
  /// Reviewers and owners may do this without edit rights on the plan.
  /// [text] is the return reason or the evidence's name.
  Future<ProjectDetail> act(
    ProjectDetail current,
    Deliverable d,
    DeliverableAction action, {
    String text = '',
  });
}

/// What [ProjectDetailRepository.act] does to a deliverable.
enum DeliverableAction {
  submit('submit'),
  accept('accept'),
  giveBack('return'),
  evidence('evidence');

  const DeliverableAction(this.code);

  /// The server's name for it.
  final String code;

  /// [current] with this action applied to [d], as the server applies it.
  ProjectDetail apply(
    ProjectDetail current,
    Deliverable d,
    String text,
    DateTime now,
  ) => switch (this) {
    submit => current.submit(d, now),
    accept => current.accept(d, now),
    giveBack => current.returnFor(d, text.trim(), now),
    evidence => current.addEvidence(d, text.trim(), now),
  };
}
