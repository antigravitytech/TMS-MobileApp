import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/environment.dart';
import '../../../core/network/api_response.dart';
import '../../../core/network/network_calls_repository.dart';
import '../../../core/services/shared_pref_service.dart';
import '../../authentication/application/account_session.dart';
import '../../authentication/domain/account.dart';
import '../../home/application/live_home.dart';
import '../domain/plan_json.dart';
import '../domain/project_draft.dart';
import '../domain/project_templates.dart';
import 'project_json.dart';

part 'live_project_setup.dart';
part 'mock_project_setup.dart';

final projectSetupRepositoryProvider = Provider<ProjectSetupRepository>((ref) {
  if (!ref.watch(environmentProvider).isLive) return MockProjectSetup();
  return LiveProjectSetup(
    ref.watch(networkCallsRepositoryProvider),
    me: ref.watch(accountSessionProvider.select((a) => a?.id)) ?? '',
    workspace: ref.watch(activeLiveWorkspaceProvider),
  );
});

/// The workspace's own templates, and my projects still being set up.
abstract interface class ProjectSetupRepository {
  Future<List<ProjectTemplate>> templates();

  /// Creates a template, or updates it when it already has an id.
  Future<ProjectTemplate> saveTemplate(ProjectTemplate template);
  Future<void> deleteTemplate(String id);

  Future<List<ProjectDraft>> drafts();

  /// Keeps [draft] on this device at once. False when the device refuses.
  Future<bool> keepDraft(ProjectDraft draft);

  /// Sends it to the server. False when that failed: the copy on this
  /// device is still there.
  Future<bool> sendDraft(ProjectDraft draft);
  Future<void> removeDraft(String id);
}
