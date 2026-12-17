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
import '../domain/project_capacity.dart';
import '../domain/project_detail.dart';
import '../domain/project_plan.dart';
import '../domain/project_reviews.dart';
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

/// A file uploaded to a project, ready to attach by its id.
typedef ProjectFile = ({String id, String url, String name});

/// One project with its plan. Each save is based on the version that was
/// read, and throws a conflict failure when someone else saved first.
abstract class ProjectDetailRepository {
  Future<ProjectDetail> load(String projectId);

  /// Deliverables across the workspace waiting for me to review.
  Future<List<ProjectReview>> reviews();

  /// Every plan I can see, for people's workload.
  Future<List<NamedPlan>> plans();

  /// Approved leave in the workspace.
  Future<List<Leave>> leave();

  /// Saves the whole plan. [fileIds] are uploads its text uses.
  Future<ProjectDetail> savePlan(
    ProjectDetail current,
    ProjectPlan next, {
    List<String> fileIds = const [],
  });

  /// Saves only what a task's own person may change, which needs no rights
  /// on the plan. [log] is the activity line it leaves.
  Future<ProjectDetail> saveTask(
    ProjectDetail current,
    PlanTask task, {
    String? log,
  });

  /// Submits, accepts or returns a deliverable, or adds evidence to it.
  /// Reviewers and owners may do this without edit rights on the plan.
  Future<ProjectDetail> act(
    ProjectDetail current,
    String deliverable,
    DeliverableAction action, {
    String? reason,
    String? name,
    ProjectFile? file,
  });

  Future<ProjectFile> upload(String projectId, String path, String name);

  /// Runs [rule] now, or every rule that is on.
  Future<ProjectDetail> runAutomations(ProjectDetail current, {String? rule});

  /// Changes the project around the plan.
  Future<ProjectDetail> updateProject(
    ProjectDetail current,
    ProjectChange change,
  );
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
}
