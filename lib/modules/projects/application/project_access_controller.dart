import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../authentication/application/account_session.dart';
import '../data/project_access_repository.dart';
import '../domain/project_members.dart';
import 'projects_controller.dart';

/// A project's open email invitations, with invite, resend and cancel.
final projectInvitesProvider = AsyncNotifierProvider.autoDispose
    .family<ProjectInvitesController, List<ProjectInvite>, String>(
      ProjectInvitesController.new,
      retry: (_, _) => null,
    );

class ProjectInvitesController extends AsyncNotifier<List<ProjectInvite>> {
  ProjectInvitesController(this.projectId);
  final String projectId;

  ProjectAccessRepository get _repository =>
      ref.read(projectAccessRepositoryProvider);

  @override
  Future<List<ProjectInvite>> build() => guardSession(
    ref,
    () => ref.watch(projectAccessRepositoryProvider).invites(projectId),
  );

  /// Invites [email] and answers with the link to share. A blank or
  /// malformed address throws [FormatException].
  Future<String> invite(String email, String role) async {
    final address = email.trim();
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(address)) {
      throw const FormatException('email');
    }
    final link = await guardSession(
      ref,
      () => _repository.invite(projectId, address, role),
    );
    if (ref.mounted) ref.invalidateSelf();
    return link;
  }

  Future<String> resend(ProjectInvite invite) =>
      guardSession(ref, () => _repository.resend(projectId, invite));

  /// Cancels at once in the list and puts it back if refused.
  Future<void> cancel(ProjectInvite invite) async {
    final before = state.value;
    if (before == null) return;
    state = AsyncData([
      for (final i in before)
        if (i.id != invite.id) i,
    ]);
    try {
      await guardSession(ref, () => _repository.cancel(projectId, invite));
    } catch (_) {
      if (ref.mounted) state = AsyncData(before);
      rethrow;
    }
  }
}

/// Deletes a project and refreshes the project list.
final deleteProjectProvider = Provider<Future<void> Function(String id)>(
  (ref) => (id) async {
    await guardSession(
      ref,
      () => ref.read(projectAccessRepositoryProvider).delete(id),
    );
    ref.invalidate(projectsProvider);
  },
);
