import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/environment.dart';
import '../../authentication/application/account_session.dart';
import '../../authentication/domain/account.dart';
import '../../home/application/live_home.dart'
    show liveWorkspaceSelectionProvider;
import '../data/project_members_repository.dart';
import '../domain/plan_editor.dart';
import '../domain/project_detail.dart';
import '../domain/project_members.dart';
import '../domain/project_plan.dart';
import 'project_detail_controller.dart';
import 'projects_controller.dart';

/// Active workspace members, for adding people and picking owners.
final projectPeopleProvider =
    FutureProvider.autoDispose<List<ProjectCandidate>>(
      (ref) => guardSession(
        ref,
        () => ref.watch(projectMembersRepositoryProvider).workspacePeople(),
      ),
      retry: (_, _) => null,
    );

final _email = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

/// The addresses in [text], separated by spaces, commas or semicolons, and
/// the first one that isn't an address.
({List<String> emails, String? bad}) parseEmails(String text) {
  final emails = {
    for (final part in text.split(RegExp(r'[\s,;]+')))
      if (part.isNotEmpty) part.toLowerCase(),
  }.toList();
  return (
    emails: emails,
    bad: emails.where((e) => !_email.hasMatch(e)).firstOrNull,
  );
}

/// What someone still has to do on a project, to hand over when they leave:
/// open tasks, deliverables they own and work they confirm.
int unfinishedWork(ProjectDetail p, String who) {
  final open = [
    for (final d in p.plan.deliverables)
      if (d.state != DeliverableState.accepted && !d.cancelled) d,
  ];
  return p.plan.tasks.where((t) => t.owner == who && t.open).length +
      open.where((d) => d.owner == who).length +
      open
          .where((d) => d.owner != who && p.confirmersOf(d).contains(who))
          .length;
}

/// A person or address that couldn't be added, and why.
typedef NotAdded = ({String who, Object error});

/// Changes a project's people. The project is read again after each change,
/// since roles decide who may do what.
final projectTeamProvider = Provider.autoDispose.family<ProjectTeam, String>(
  ProjectTeam.new,
);

class ProjectTeam {
  const ProjectTeam(this._ref, this.projectId);
  final Ref _ref;
  final String projectId;

  ProjectMembersRepository get _repository =>
      _ref.read(projectMembersRepositoryProvider);
  ProjectDetailController get _project =>
      _ref.read(projectDetailProvider(projectId).notifier);

  Future<T> _change<T>(Future<T> Function() change) async {
    final link = _ref.keepAlive();
    try {
      final result = await guardSession(_ref, change);
      await _project.refresh();
      return result;
    } finally {
      link.close();
    }
  }

  /// Adds each person; the ones that failed are returned, and the rest join.
  Future<List<NotAdded>> add(
    List<String> people, {
    required String role,
    String title = '',
  }) => _change(() async {
    final failed = <NotAdded>[];
    for (final id in people) {
      try {
        await _repository.add(projectId, id, role: role, title: title);
      } on Object catch (error) {
        failed.add((who: id, error: error));
      }
    }
    return failed;
  });

  Future<void> setRole(ProjectMember member, String role) =>
      _change(() => _repository.update(projectId, member, role: role));

  Future<void> setTitle(ProjectMember member, String title) =>
      _change(() => _repository.update(projectId, member, title: title));

  /// The new owner was the alternate: the old one takes that place.
  Future<void> makeOwner(ProjectMember member) async {
    final info = (await _ref.read(
      projectDetailProvider(projectId).future,
    )).info;
    await _project.updateProject(
      ProjectChange(
        ownerId: member.userId,
        alternateId: info.alternateId == member.userId ? info.ownerId : null,
      ),
    );
  }

  /// Removes [member] after giving their unfinished work to [to].
  Future<void> remove(ProjectMember member, {String? to}) async {
    if (to != null) {
      await _project.edit((e) => e.handOverAll(member.userId, to));
    }
    await _change(() => _repository.remove(projectId, member));
  }

  /// Invites each address; the ones that failed are returned.
  Future<List<NotAdded>> invite(List<String> emails, String role) =>
      _change(() async {
        final failed = <NotAdded>[];
        for (final email in emails) {
          try {
            await _repository.invite(projectId, email, role);
          } on Object catch (error) {
            failed.add((who: email, error: error));
          }
        }
        return failed;
      });

  /// Sends an invitation again and answers with its new link.
  Future<String> resend(ProjectInvite invite) =>
      _change(() => _repository.resendInvite(projectId, invite));

  Future<void> cancel(ProjectInvite invite) =>
      _change(() => _repository.cancelInvite(projectId, invite));
}

/// Deletes a project and refreshes the project lists.
final deleteProjectProvider = Provider<Future<void> Function(String id)>(
  (ref) => (id) async {
    await guardSession(
      ref,
      () => ref.read(projectMembersRepositoryProvider).deleteProject(id),
    );
    ref
      ..invalidate(projectsProvider)
      ..invalidate(projectListProvider)
      ..invalidate(projectReviewsProvider);
  },
);

/// Invitations to projects waiting for my answer, from any workspace.
final myProjectInvitesProvider =
    AsyncNotifierProvider.autoDispose<MyProjectInvites, List<MyProjectInvite>>(
      MyProjectInvites.new,
      retry: (_, _) => null,
    );

class MyProjectInvites extends AsyncNotifier<List<MyProjectInvite>> {
  @override
  Future<List<MyProjectInvite>> build() => guardSession(
    ref,
    () => ref.watch(projectMembersRepositoryProvider).myInvites(),
  );

  /// Accepts or declines, and answers with the project joined. Its
  /// workspace becomes the active one, so the project can be opened.
  Future<JoinedProject?> answer(
    MyProjectInvite invite, {
    required bool accept,
  }) async {
    final joined = await guardSession(
      ref,
      () => ref
          .read(projectMembersRepositoryProvider)
          .answer(invite, accept: accept),
    );
    if (!ref.mounted) return joined;
    state = AsyncData([
      for (final i in state.value ?? const <MyProjectInvite>[])
        if (i.token != invite.token) i,
    ]);
    if (joined != null) {
      // Joining may add a workspace to the account.
      ref
        ..invalidate(accountWorkspacesProvider)
        ..invalidate(projectsProvider)
        ..invalidate(projectListProvider);
      if (ref.read(environmentProvider).isLive) await _enter(joined);
    }
    return joined;
  }

  /// Makes the joined project's workspace the active one.
  Future<void> _enter(JoinedProject joined) async {
    // A failed list is retried for a while; the first answer is enough. They
    // did join, so without one only the switch has to wait.
    final answer = Completer<List<AccountWorkspace>>();
    final list = ref.listen(accountWorkspacesProvider, (_, now) {
      if (answer.isCompleted || (now.isLoading && !now.hasError)) return;
      answer.complete(now.hasError ? const [] : now.value);
    }, fireImmediately: true);
    final spaces = await answer.future;
    list.close();
    if (!ref.mounted) return;
    final space = spaces.where((w) => w.id == joined.workspaceId).firstOrNull;
    if (space != null) {
      ref.read(liveWorkspaceSelectionProvider.notifier).select(space);
    }
  }
}

/// Invitations put off until later, by token, for as long as the app runs.
/// They stay in the notifications.
final laterInvitesProvider = NotifierProvider<LaterInvites, Set<String>>(
  LaterInvites.new,
);

class LaterInvites extends Notifier<Set<String>> {
  @override
  Set<String> build() => const {};
  void add(String token) => state = {...state, token};
}

/// The invitations to ask about now: those not put off.
final waitingInvitesProvider = Provider.autoDispose<List<MyProjectInvite>>((
  ref,
) {
  final later = ref.watch(laterInvitesProvider);
  return [
    for (final i in ref.watch(myProjectInvitesProvider).value ?? const [])
      if (!later.contains(i.token)) i,
  ];
});
