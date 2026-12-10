import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../authentication/application/account_session.dart';
import '../data/project_members_repository.dart';
import '../domain/project_members.dart';
import 'project_detail_controller.dart';

/// A project's members and the workspace people who could join. Adding or
/// removing someone also reloads the plan, whose pickers list members.
final projectMembersProvider = AsyncNotifierProvider.autoDispose
    .family<ProjectMembersController, ProjectTeam, String>(
      ProjectMembersController.new,
      retry: (_, _) => null,
    );

class ProjectMembersController extends AsyncNotifier<ProjectTeam> {
  ProjectMembersController(this.projectId);
  final String projectId;

  ProjectMembersRepository get _repository =>
      ref.read(projectMembersRepositoryProvider);

  @override
  Future<ProjectTeam> build() => guardSession(
    ref,
    () => ref.watch(projectMembersRepositoryProvider).load(projectId),
  );

  /// Adds [person] and returns the new membership. Failures are thrown.
  Future<ProjectMember> add(ProjectCandidate person) async {
    final member = await guardSession(
      ref,
      () => _repository.add(projectId, person),
    );
    final team = state.value;
    if (ref.mounted && team != null) {
      state = AsyncData(
        ProjectTeam(
          members: [...team.members, member],
          candidates: team.candidates,
        ),
      );
    }
    ref.invalidate(projectDetailProvider(projectId));
    return member;
  }

  /// Gives [member] project role [role]. The list updates at once and comes
  /// back on failure. The plan reloads, since roles decide who may review.
  Future<void> setRole(ProjectMember member, String role) async {
    final before = state.value;
    if (before == null || !member.roleChangeable) return;
    ProjectTeam replaced(ProjectMember next) => ProjectTeam(
      members: [for (final m in before.members) m.id == member.id ? next : m],
      candidates: before.candidates,
    );
    state = AsyncData(replaced(member.withRole(role)));
    try {
      final saved = await guardSession(
        ref,
        () => _repository.setRole(projectId, member, role),
      );
      if (ref.mounted) state = AsyncData(replaced(saved));
      ref.invalidate(projectDetailProvider(projectId));
    } catch (_) {
      if (ref.mounted) state = AsyncData(before);
      rethrow;
    }
  }

  /// Removes [member]; the list updates at once and comes back on failure.
  Future<void> remove(ProjectMember member) async {
    final before = state.value;
    if (before == null || !member.removable) return;
    state = AsyncData(
      ProjectTeam(
        members: [
          for (final m in before.members)
            if (m.id != member.id) m,
        ],
        candidates: before.candidates,
      ),
    );
    try {
      await guardSession(ref, () => _repository.remove(projectId, member));
      ref.invalidate(projectDetailProvider(projectId));
    } catch (_) {
      if (ref.mounted) state = AsyncData(before);
      rethrow;
    }
  }
}
