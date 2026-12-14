import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/environment.dart';
import '../../authentication/application/account_session.dart';
import '../../home/application/live_home.dart';
import '../../workspace/application/local_workspaces.dart';
import '../../workspace/domain/workspace_kind.dart';
import '../data/admin_repository.dart';
import '../data/people_admin_repository.dart';
import '../domain/admin.dart';

/// The open workspace's kind, in mock and live mode.
final adminKindProvider = Provider.autoDispose<WorkspaceKind>((ref) {
  if (ref.watch(environmentProvider).isLive) {
    final w = ref.watch(activeLiveWorkspaceProvider);
    final name = w?.kind == 'specials' ? w?.subtype : w?.kind;
    return WorkspaceKind.values.where((k) => k.name == name).firstOrNull ??
        WorkspaceKind.business;
  }
  return ref.watch(localWorkspacesProvider).value?.active?.kind ??
      WorkspaceKind.business;
});

/// My role in the open workspace.
final workspaceRoleProvider = FutureProvider.autoDispose<MemberRole>(
  (ref) => guardSession(ref, () => ref.watch(adminRepositoryProvider).myRole()),
  retry: (_, _) => null,
);

/// Whether I can open the workspace admin pages.
final canManageWorkspaceProvider = Provider.autoDispose<bool>(
  (ref) => switch (ref.watch(workspaceRoleProvider).value) {
    MemberRole.owner || MemberRole.admin => true,
    _ => false,
  },
);

final _email = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

/// The catalog key of what's wrong with [invite], or null.
String? inviteError(MemberInvite invite, List<WorkspaceMember> members) {
  final email = invite.email.trim().toLowerCase();
  if (!_email.hasMatch(email)) return 'admin.invite.bad_email';
  if (members.any((m) => m.email.toLowerCase() == email)) {
    return 'admin.invite.already';
  }
  return null;
}

final membersProvider =
    AsyncNotifierProvider.autoDispose<MembersController, List<WorkspaceMember>>(
      MembersController.new,
      retry: (_, _) => null,
    );

class MembersController extends AsyncNotifier<List<WorkspaceMember>> {
  AdminRepository get _repository => ref.read(adminRepositoryProvider);

  @override
  Future<List<WorkspaceMember>> build() =>
      guardSession(ref, () => ref.watch(adminRepositoryProvider).members());

  Future<WorkspaceMember> invite(MemberInvite invite) async {
    final member = await guardSession(ref, () => _repository.invite(invite));
    if (ref.mounted) state = AsyncData([...?state.value, member]);
    return member;
  }

  Future<WorkspaceMember> setRole(WorkspaceMember member, MemberRole role) =>
      _replace(() => _repository.setRole(member, role));

  Future<WorkspaceMember> setActive(WorkspaceMember member, bool active) =>
      _replace(() => _repository.setActive(member, active));

  Future<void> remove(WorkspaceMember member) async {
    await guardSession(ref, () => _repository.remove(member));
    if (ref.mounted) {
      state = AsyncData([
        for (final m in state.value ?? const <WorkspaceMember>[])
          if (m.id != member.id) m,
      ]);
    }
  }

  /// Saves [member]'s profile after [validPersonEdit], which throws
  /// [PersonEditError] for a missing first name.
  Future<WorkspaceMember> updatePerson(
    WorkspaceMember member,
    PersonEdit edit,
  ) {
    final valid = validPersonEdit(edit);
    return _replace(() => _repository.updatePerson(member, valid));
  }

  Future<void> resend(WorkspaceMember invite) =>
      guardSession(ref, () => _repository.resendInvite(invite));

  Future<WorkspaceMember> _replace(
    Future<WorkspaceMember> Function() write,
  ) async {
    final updated = await guardSession(ref, write);
    if (ref.mounted) {
      state = AsyncData([
        for (final m in state.value ?? const <WorkspaceMember>[])
          m.id == updated.id ? updated : m,
      ]);
    }
    return updated;
  }
}

/// The catalog key of what's wrong with [routine], or null.
String? routineError(Routine routine) {
  if (routine.title.trim().isEmpty) return 'admin.routines.need_title';
  if (routine.scope == RoutineScope.team && routine.teamId == null) {
    return 'admin.routines.pick_team';
  }
  if (routine.scope == RoutineScope.person && routine.userId == null) {
    return 'admin.routines.pick_person';
  }
  if (routine.kind == RoutineKind.report) {
    final asked = routine.fields.where((f) => f.label.trim().isNotEmpty);
    if (!asked.any((f) => f.required)) return 'admin.routines.questions_hint';
  }
  return null;
}

final routinesProvider =
    AsyncNotifierProvider.autoDispose<RoutinesController, List<Routine>>(
      RoutinesController.new,
      retry: (_, _) => null,
    );

class RoutinesController extends AsyncNotifier<List<Routine>> {
  AdminRepository get _repository => ref.read(adminRepositoryProvider);

  @override
  Future<List<Routine>> build() =>
      guardSession(ref, () => ref.watch(adminRepositoryProvider).routines());

  Future<Routine> save(Routine routine) async {
    final saved = await guardSession(
      ref,
      () => _repository.saveRoutine(routine),
    );
    if (ref.mounted) {
      final list = state.value ?? const <Routine>[];
      state = AsyncData(
        routine.id.isEmpty
            ? [...list, saved]
            : [for (final r in list) r.id == saved.id ? saved : r],
      );
    }
    return saved;
  }

  Future<Routine> setActive(Routine routine, bool active) async {
    final saved = await guardSession(
      ref,
      () => _repository.setRoutineActive(routine, active),
    );
    if (ref.mounted) {
      state = AsyncData([
        for (final r in state.value ?? const <Routine>[])
          r.id == saved.id ? saved : r,
      ]);
    }
    return saved;
  }

  Future<void> delete(Routine routine) async {
    await guardSession(ref, () => _repository.deleteRoutine(routine));
    if (ref.mounted) {
      state = AsyncData([
        for (final r in state.value ?? const <Routine>[])
          if (r.id != routine.id) r,
      ]);
    }
  }
}

final routineLogsProvider = FutureProvider.autoDispose
    .family<RoutineLogs, Routine>(
      (ref, routine) => guardSession(
        ref,
        () => ref.watch(adminRepositoryProvider).routineLogs(routine),
      ),
      retry: (_, _) => null,
    );

/// The workspace's teams, to move a member between.
final memberTeamsProvider = FutureProvider.autoDispose<List<RoutineTarget>>(
  (ref) => guardSession(ref, ref.watch(adminRepositoryProvider).teams),
  retry: (_, _) => null,
);

/// Teams and people a routine can be for.
final routineTargetsProvider =
    FutureProvider.autoDispose<
      ({List<RoutineTarget> teams, List<RoutineTarget> people})
    >((ref) async {
      final repository = ref.watch(adminRepositoryProvider);
      final teams = await guardSession(ref, repository.teams);
      final people = await guardSession(ref, repository.people);
      return (teams: teams, people: people);
    }, retry: (_, _) => null);

final workspaceSettingsProvider =
    AsyncNotifierProvider.autoDispose<
      WorkspaceSettingsController,
      WorkspaceSettings
    >(WorkspaceSettingsController.new, retry: (_, _) => null);

class WorkspaceSettingsController extends AsyncNotifier<WorkspaceSettings> {
  @override
  Future<WorkspaceSettings> build() =>
      guardSession(ref, () => ref.watch(adminRepositoryProvider).settings());

  Future<void> save(WorkspaceSettings settings) async {
    final saved = await guardSession(
      ref,
      () => ref.read(adminRepositoryProvider).saveSettings(settings),
    );
    if (ref.mounted) state = AsyncData(saved);
  }

  /// Renames the workspace everywhere it shows: the account's workspace list
  /// live, or the local workspace in mock mode.
  Future<void> rename(String name) async {
    final saved = await guardSession(
      ref,
      () => ref.read(adminRepositoryProvider).rename(name),
    );
    if (!ref.mounted) return;
    state = AsyncData(saved);
    if (ref.read(environmentProvider).isLive) {
      ref.invalidate(accountWorkspacesProvider);
    } else if (ref.read(localWorkspacesProvider).value?.active case final w?) {
      await ref.read(localWorkspacesProvider.notifier).rename(w.id, name);
    }
  }

  Future<void> setLogo(String path, String fileName) async {
    final saved = await guardSession(
      ref,
      () => ref.read(adminRepositoryProvider).setLogo(path, fileName),
    );
    if (!ref.mounted) return;
    state = AsyncData(saved);
    if (ref.read(environmentProvider).isLive) {
      ref.invalidate(accountWorkspacesProvider);
    }
  }
}

final organogramProvider = FutureProvider.autoDispose<List<OrgNode>>(
  (ref) =>
      guardSession(ref, () => ref.watch(adminRepositoryProvider).organogram()),
  retry: (_, _) => null,
);

const _logoTypes = {'png', 'jpg', 'jpeg', 'gif', 'webp', 'bmp', 'tif', 'tiff'};

/// The catalog key of why [fileName] can't be a logo, or null. The server
/// takes PNG, JPEG, GIF, WEBP, BMP and TIFF, and refuses SVG.
String? logoError(String fileName) =>
    _logoTypes.contains(fileName.split('.').last.toLowerCase())
    ? null
    : 'admin.settings.logo_type';

/// The catalog key of what's wrong with a new workspace name, or null.
String? workspaceNameError(String name) => switch (name.trim().length) {
  0 => 'admin.settings.need_name',
  > 100 => 'admin.settings.long_name',
  _ => null,
};

/// The People CSV, or null in the preview.
final exportPeopleProvider = Provider<Future<Uint8List> Function()?>((ref) {
  final repository = ref.watch(peopleAdminRepositoryProvider);
  if (repository == null) return null;
  return () => guardSession(ref, repository.exportPeople);
});

/// A pending invite's link to copy, or null in the preview.
final inviteLinkProvider =
    Provider<Future<String> Function(WorkspaceMember invite)?>((ref) {
      final repository = ref.watch(peopleAdminRepositoryProvider);
      if (repository == null) return null;
      return (invite) => guardSession(ref, () => repository.inviteLink(invite));
    });
