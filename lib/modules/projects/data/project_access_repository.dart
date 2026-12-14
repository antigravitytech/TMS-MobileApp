import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/environment.dart';
import '../../../core/network/api_response.dart';
import '../../../core/network/network_calls_repository.dart';
import '../../authentication/domain/account.dart';
import '../domain/project_members.dart';

part 'live_project_access.dart';
part 'mock_project_access.dart';

final projectAccessRepositoryProvider = Provider<ProjectAccessRepository>(
  (ref) => ref.watch(environmentProvider).isLive
      ? LiveProjectAccess(ref.watch(networkCallsRepositoryProvider))
      : const MockProjectAccess(),
);

/// Deleting a project and inviting people from outside it by email, as the
/// web's project settings and People panel do.
abstract interface class ProjectAccessRepository {
  Future<void> delete(String projectId);

  /// Invitations nobody has answered yet.
  Future<List<ProjectInvite>> invites(String projectId);

  /// Emails an invitation with [role] and answers with its link.
  Future<String> invite(String projectId, String email, String role);
  Future<void> cancel(String projectId, ProjectInvite invite);

  /// Sends the email again and answers with a fresh link.
  Future<String> resend(String projectId, ProjectInvite invite);
}
