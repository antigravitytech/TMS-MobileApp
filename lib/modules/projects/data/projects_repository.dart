import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/config/environment.dart';
import '../../../core/network/api_response.dart';
import '../../../core/network/network_calls_repository.dart';
import '../../authentication/application/account_session.dart';
import '../../authentication/domain/account.dart';
import '../../home/application/live_home.dart';
import '../domain/project.dart';
import '../domain/project_plan.dart';
import '../domain/project_rules.dart';
import 'live_project_detail_repository.dart';
import 'project_detail_repository.dart';

part 'live_projects_repository.dart';
part 'mock_projects_repository.dart';

final projectsRepositoryProvider = Provider<ProjectsRepository>((ref) {
  if (!ref.watch(environmentProvider).isLive) {
    final account = ref.read(accountSessionProvider);
    return MockProjectsRepository(
      account == null
          ? 'Chioma Okafor'
          : '${account.firstName} ${account.lastName}',
      plans: ref.watch(mockProjectPlansProvider),
    );
  }
  return LiveProjectsRepository(
    ref.watch(networkCallsRepositoryProvider),
    workspace: ref.watch(activeLiveWorkspaceProvider),
  );
});

abstract class ProjectsRepository {
  /// Projects the user can see, with the figures their cards show.
  Future<List<ProjectItem>> list();

  /// Creates a project with just a name; the server fills the rest.
  Future<ProjectItem> create(String name);

  /// Creates a project from the New project wizard and saves its plan.
  Future<ProjectItem> createWithPlan(NewProjectRequest request);
}
