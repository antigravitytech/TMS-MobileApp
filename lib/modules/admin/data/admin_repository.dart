import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/environment.dart';
import '../../../core/network/authorized_download.dart';
import '../../../core/network/network_calls_repository.dart';
import '../../authentication/application/account_session.dart';
import '../../home/application/live_home.dart';
import '../../workspace/application/local_workspaces.dart';
import '../../workspace/application/workspace_preview.dart';
import '../domain/admin.dart';
import 'live_admin_repository.dart';
import 'mock_admin_repository.dart';

/// Preview edits, kept per workspace for the whole app session.
final mockAdminStoreProvider = Provider<MockAdminStore>(
  (_) => MockAdminStore(),
);

final adminRepositoryProvider = Provider<AdminRepository>((ref) {
  if (ref.watch(environmentProvider).isLive) {
    return LiveAdminRepository(
      ref.watch(networkCallsRepositoryProvider),
      download: ref.watch(authorizedDownloadProvider),
      workspace: ref.watch(activeLiveWorkspaceProvider),
      me: ref.watch(accountSessionProvider.select((a) => a?.id)),
    );
  }
  final preview = ref.watch(workspacePreviewProvider);
  return MockAdminRepository(
    ref.watch(mockAdminStoreProvider),
    space: ref.watch(localWorkspacesProvider).value?.active,
    me: '${preview.firstName} ${preview.lastName}',
  );
});

/// Running a workspace: people and roles, routines and settings. Owners
/// and admins use these; members can only read their own role.
abstract class AdminRepository {
  Future<MemberRole> myRole();

  /// Active and deactivated members, then pending invites.
  Future<List<WorkspaceMember>> members();
  Future<WorkspaceMember> invite(MemberInvite invite);
  Future<WorkspaceMember> setRole(WorkspaceMember member, MemberRole role);
  Future<WorkspaceMember> setActive(WorkspaceMember member, bool active);

  /// Removes a member, or cancels an invite.
  Future<void> remove(WorkspaceMember member);
  Future<void> resendInvite(WorkspaceMember invite);

  /// Saves an active member's profile, team and manager.
  Future<WorkspaceMember> updatePerson(WorkspaceMember member, PersonEdit edit);

  Future<List<Routine>> routines();

  /// When my routines fall due, for the calendar.
  Future<List<RoutineDue>> myRoutineDates();

  /// Creates [routine] when it has no id, otherwise saves it.
  Future<Routine> saveRoutine(Routine routine);
  Future<Routine> setRoutineActive(Routine routine, bool active);
  Future<void> deleteRoutine(Routine routine);
  Future<RoutineLogs> routineLogs(Routine routine);

  /// Teams a routine can be for.
  Future<List<RoutineTarget>> teams();

  /// Signup-link requests waiting for approval.
  Future<List<JoinRequest>> joinRequests();
  Future<void> answerJoinRequest(JoinRequest request, {required bool approve});

  Future<SignupLink> signupLink();
  Future<SignupLink> setSignupLink({required bool enabled});

  /// A new token; the old link stops working.
  Future<SignupLink> regenerateSignupLink();

  /// Invites several people at once; bad rows come back as skipped.
  Future<BulkResult> bulkInvite(List<MemberInvite> invites);

  /// Invites everyone in a CSV file at [path].
  Future<BulkResult> uploadCsv(String path, String name);

  /// The CSV header row the upload expects.
  Future<Uint8List> csvTemplate();

  /// People a routine can be for.
  Future<List<RoutineTarget>> people();

  /// Reporting lines; people without a manager are roots.
  Future<List<OrgNode>> organogram();

  Future<WorkspaceSettings> settings();
  Future<WorkspaceSettings> saveSettings(WorkspaceSettings settings);

  /// Renames the workspace and returns the fresh settings.
  Future<WorkspaceSettings> rename(String name);

  /// Uploads [path] as the logo and returns the fresh settings.
  Future<WorkspaceSettings> setLogo(String path, String fileName);
}
