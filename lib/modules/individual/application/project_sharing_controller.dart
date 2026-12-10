import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_response.dart';
import '../../authentication/application/account_session.dart';
import '../../authentication/domain/account.dart';
import '../data/project_sharing_repository.dart';
import '../domain/project_sharing.dart';

/// The project or task whose access is shown.
typedef ProjectAccessKey = ({
  String workspaceId,
  String projectId,
  ShareTarget type,
});
typedef SharingState = ({ProjectAccess access, bool canManage, bool saving});

enum SharingInputError implements Exception { email, alreadyInvited }

final sharingProjectsProvider = FutureProvider.autoDispose
    .family<List<ShareProject>, String>(
      (ref, id) => guardSession(
        ref,
        () => ref.watch(projectSharingRepositoryProvider).projects(id),
      ),
      retry: (_, _) => null,
    );

final _sharingRoleProvider = FutureProvider.autoDispose.family<String, String>(
  (ref, id) => guardSession(
    ref,
    () => ref.watch(projectSharingRepositoryProvider).workspaceRole(id),
  ),
  retry: (_, _) => null,
);

final projectSharingProvider = AsyncNotifierProvider.autoDispose
    .family<ProjectSharingController, SharingState, ProjectAccessKey>(
      ProjectSharingController.new,
      retry: (_, _) => null,
    );

class ProjectSharingController extends AsyncNotifier<SharingState> {
  ProjectSharingController(this.key);
  final ProjectAccessKey key;

  @override
  Future<SharingState> build() async {
    final repository = ref.watch(projectSharingRepositoryProvider);
    final accountId = ref.watch(
      accountSessionProvider.select((account) => account?.id),
    );
    final [accessResponse, roleResponse] = await Future.wait<Object>([
      guardSession(
        ref,
        () => repository.access(key.workspaceId, key.projectId, type: key.type),
      ),
      ref.watch(_sharingRoleProvider(key.workspaceId).future),
    ]);
    final access = accessResponse as ProjectAccess;
    final role = roleResponse as String;
    return (
      access: access,
      canManage:
          role == 'owner' || role == 'admin' || access.ownerId == accountId,
      saving: false,
    );
  }

  void retry() {
    ref.invalidate(_sharingRoleProvider(key.workspaceId));
    ref.invalidateSelf();
  }

  bool _validEmail(String email) =>
      RegExp(r'^[^\s@,]+@[^\s@,]+\.[^\s@,]+$').hasMatch(email.trim());

  Future<void> invite(
    String email,
    ShareLevel level,
    Set<ClientPermission> permissions,
  ) async {
    final normalized = normalizeClientEmail(email);
    if (!_validEmail(normalized)) throw SharingInputError.email;
    if (state.value?.access.entries.any(
          (person) => normalizeClientEmail(person.email) == normalized,
        ) ==
        true) {
      throw SharingInputError.alreadyInvited;
    }
    if (level == ShareLevel.none) {
      throw const AccountFailure(NetworkFailureType.validation);
    }
    await _update({
      'action': 'invite',
      'emails': [normalized],
      'level': level.name,
      'role': 'client',
      'client_can': _permissionCodes(permissions),
    });
  }

  /// Invites people by email at [level], as the web's share dialog does.
  /// Returns how many were invited.
  Future<int> inviteMembers(
    List<String> emails,
    ShareLevel level, {
    String message = '',
  }) async {
    final normalized = {
      for (final e in emails)
        if (e.trim().isNotEmpty) normalizeClientEmail(e),
    };
    if (normalized.isEmpty || !normalized.every(_validEmail)) {
      throw SharingInputError.email;
    }
    final existing = {
      for (final person in state.value?.access.entries ?? const [])
        normalizeClientEmail(person.email),
    };
    if (normalized.every(existing.contains)) {
      throw SharingInputError.alreadyInvited;
    }
    if (level == ShareLevel.none) {
      throw const AccountFailure(NetworkFailureType.validation);
    }
    final fresh = [
      for (final e in normalized)
        if (!existing.contains(e)) e,
    ];
    await _update({
      'action': 'invite',
      'emails': fresh,
      'level': level.name,
      if (message.trim().isNotEmpty) 'message': message.trim(),
    });
    return fresh.length;
  }

  Future<void> setLink(ShareLevel level) =>
      _update({'action': 'set_link', 'level': level.name});

  Future<void> setLevel(ProjectAccessEntry entry, ShareLevel level) => _update({
    'action': 'set_level',
    'entry_id': entry.id,
    'level': level.name,
  }, entry: entry);

  Future<void> setPermissions(
    ProjectAccessEntry entry,
    Set<ClientPermission> permissions,
  ) => _update({
    'action': 'set_client',
    'entry_id': entry.id,
    'client_can': _permissionCodes(permissions),
  }, entry: entry);

  Future<void> resend(ProjectAccessEntry entry) =>
      _update({'action': 'resend', 'entry_id': entry.id}, entry: entry);

  Future<void> remove(ProjectAccessEntry entry) =>
      _update({'action': 'remove', 'entry_id': entry.id}, entry: entry);

  List<String> _permissionCodes(Set<ClientPermission> permissions) => [
    for (final permission in ClientPermission.values)
      if (permissions.contains(permission)) permission.name,
  ];

  Future<void> _update(
    Map<String, Object?> change, {
    ProjectAccessEntry? entry,
  }) async {
    final current = state.value;
    if (current == null || !current.canManage) {
      throw const AccountFailure(NetworkFailureType.forbidden);
    }
    if (current.saving) throw const AccountFailure(NetworkFailureType.conflict);
    if (entry != null &&
        !current.access.entries.any((person) => person.id == entry.id)) {
      throw const AccountFailure(NetworkFailureType.notFound);
    }
    final accountId = ref.read(accountSessionProvider)?.id;
    final keepAlive = ref.keepAlive();
    state = AsyncData((
      access: current.access,
      canManage: current.canManage,
      saving: true,
    ));
    ProjectAccess? updated;
    try {
      final repository = ref.read(projectSharingRepositoryProvider);
      final saved = await guardSession(
        ref,
        () => repository.update(
          key.workspaceId,
          key.projectId,
          change,
          type: key.type,
        ),
      );
      updated = saved;
      if (ref.mounted && ref.read(accountSessionProvider)?.id == accountId) {
        ref
            .read(projectShareUpdatesProvider(key.workspaceId).notifier)
            .put(saved);
      }
    } finally {
      if (ref.mounted && ref.read(accountSessionProvider)?.id == accountId) {
        state = AsyncData((
          access: updated ?? current.access,
          canManage: current.canManage,
          saving: false,
        ));
      }
      keepAlive.close();
    }
  }
}

final projectShareUpdatesProvider = NotifierProvider.autoDispose
    .family<ProjectShareUpdates, Map<String, ProjectAccess>, String>(
      ProjectShareUpdates.new,
    );

class ProjectShareUpdates extends Notifier<Map<String, ProjectAccess>> {
  ProjectShareUpdates(this.workspaceId);
  final String workspaceId;

  @override
  Map<String, ProjectAccess> build() {
    ref.watch(accountSessionProvider.select((account) => account?.id));
    return const {};
  }

  void put(ProjectAccess access) =>
      state = {...state, access.project.id: access};
}
