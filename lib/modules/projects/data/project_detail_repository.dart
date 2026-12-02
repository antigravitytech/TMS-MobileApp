import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/environment.dart';
import '../../../core/network/network_calls_repository.dart';
import '../../authentication/application/account_session.dart';
import '../../workspace/application/workspace_preview.dart';
import '../domain/project_plan.dart';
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
    );
  }
  final preview = ref.read(workspacePreviewProvider);
  return MockProjectDetailRepository(
    ref.watch(projectsRepositoryProvider),
    me: '${preview.firstName} ${preview.lastName}',
    store: ref.watch(mockProjectPlansProvider),
  );
});

/// One project with its plan.
abstract class ProjectDetailRepository {
  Future<ProjectDetail> load(String projectId);

  /// Saves [next], a change made to [previous]. Throws a conflict failure
  /// when someone else saved the plan first.
  Future<ProjectDetail> save(ProjectDetail previous, ProjectDetail next);
}
