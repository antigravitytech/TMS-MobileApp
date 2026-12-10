import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_response.dart';
import '../../authentication/application/account_session.dart';
import '../../authentication/domain/account.dart';
import '../../chat/application/chat_session.dart';
import '../../chat/data/chat_directory.dart';
import '../../chat/data/chat_repository.dart';
import '../../tasks/application/tasks_controller.dart';
import '../../tasks/domain/task.dart';
import '../data/project_sharing_repository.dart';
import '../domain/project_sharing.dart';
import 'client_directory.dart';
import 'project_sharing_controller.dart';

/// Who an invite brings in: a teammate or a client.
enum CollaboratorRole { member, client }

/// The Collaborators page filters, with the web's counts.
enum CollaboratorFilter {
  all,
  member,
  client,
  pending;

  bool matches(Collaborator c) => switch (this) {
    all => true,
    member => !c.isClient,
    client => c.isClient,
    pending => c.pending,
  };
}

/// Why an invite wasn't sent.
enum CollaboratorInviteError implements Exception { noEmail, noProject }

/// The web's Invite people form.
typedef CollaboratorInvite = ({
  CollaboratorRole role,
  List<String> emails,
  String? projectId,
  ShareLevel level,
  Set<ClientPermission> permissions,
  String message,
});

final _email = RegExp(r'^[^\s@,]+@[^\s@,]+\.[^\s@,]+$');

bool isInviteEmail(String value) => _email.hasMatch(value.trim());

/// Splits typed or pasted text into lowercase emails, and what wasn't one.
({List<String> emails, String rest}) splitInviteEmails(String raw) {
  final parts = raw
      .split(RegExp(r'[\s,;]+'))
      .map((e) => e.trim().toLowerCase())
      .where((e) => e.isNotEmpty);
  return (
    emails: parts.where(isInviteEmail).toSet().toList(),
    rest: parts.where((e) => !isInviteEmail(e)).join(' '),
  );
}

/// People shown for [filter] whose name, email or shared items contain
/// [query].
List<Collaborator> filterCollaborators(
  List<Collaborator> people,
  CollaboratorFilter filter,
  String query,
) {
  final q = query.trim().toLowerCase();
  return [
    for (final c in people)
      if (filter.matches(c) &&
          (q.isEmpty ||
              [
                c.email,
                c.user?.name ?? '',
                for (final a in c.access) a.item.name,
              ].join(' ').toLowerCase().contains(q)))
        c,
  ];
}

/// My tasks, for "Share a project or task".
final shareTasksProvider = FutureProvider.autoDispose
    .family<List<ShareProject>, String>(
      (ref, id) => guardSession(
        ref,
        () => ref.watch(projectSharingRepositoryProvider).tasks(id),
      ),
      retry: (_, _) => null,
    );

final collaboratorsProvider = AsyncNotifierProvider.autoDispose
    .family<CollaboratorsController, List<Collaborator>, String>(
      CollaboratorsController.new,
      retry: (_, _) => null,
    );

/// Everyone I work with in an Individual workspace, and what each can open:
/// invite, change a level, take access away and set what a client sees.
class CollaboratorsController extends AsyncNotifier<List<Collaborator>> {
  CollaboratorsController(this.workspaceId);
  final String workspaceId;
  var _saving = false;

  ProjectSharingRepository get _repository =>
      ref.read(projectSharingRepositoryProvider);

  @override
  Future<List<Collaborator>> build() => guardSession(
    ref,
    () => ref.watch(projectSharingRepositoryProvider).people(workspaceId),
  );

  Future<void> setLevel(CollaboratorAccess access, ShareLevel level) => _act(
    access.item,
    {'action': 'set_level', 'entry_id': access.entryId, 'level': level.name},
  );

  Future<void> remove(CollaboratorAccess access) =>
      _act(access.item, {'action': 'remove', 'entry_id': access.entryId});

  /// Sets what a client sees on everything shared with them.
  Future<void> setPermissions(
    Collaborator client,
    Set<ClientPermission> permissions,
  ) => _run(() async {
    for (final access in client.access) {
      await _update(access.item, {
        'action': 'set_client',
        'entry_id': access.entryId,
        'client_can': _codes(permissions),
      });
    }
  });

  /// Invites people to a project, as the web's Invite people form does.
  /// Returns how many were invited.
  Future<int> invite(CollaboratorInvite invite) async {
    final emails = {
      for (final e in invite.emails)
        if (e.trim().isNotEmpty) normalizeClientEmail(e),
    }.toList();
    if (emails.isEmpty) throw CollaboratorInviteError.noEmail;
    if (!emails.every(isInviteEmail)) throw SharingInputError.email;
    final project = invite.projectId;
    if (project == null) throw CollaboratorInviteError.noProject;
    final client = invite.role == CollaboratorRole.client;
    await _act(
      (type: ShareTarget.project, id: project, name: ''),
      {
        'action': 'invite',
        'emails': emails,
        'role': invite.role.name,
        // A client who may comment gets comment access, otherwise view.
        'level': client
            ? (invite.permissions.contains(ClientPermission.comment)
                      ? ShareLevel.comment
                      : ShareLevel.view)
                  .name
            : invite.level.name,
        if (client) 'client_can': _codes(invite.permissions),
        if (invite.message.trim().isNotEmpty) 'message': invite.message.trim(),
      },
    );
    return emails.length;
  }

  /// Opens a direct chat with someone who has joined.
  Future<void> chat(Collaborator person) async {
    final user = person.user;
    final me = ref.read(accountSessionProvider)?.id;
    if (user == null || person.pending) {
      throw const AccountFailure(NetworkFailureType.notFound);
    }
    if (me == null) throw const AccountFailure(NetworkFailureType.forbidden);
    if (user.id == me) throw ClientMessageUnavailable.self;
    final row = await guardSession(
      ref,
      () => ref
          .read(chatRepositoryProvider)
          .startDirect(
            ChatContact('', 'a1', person.name, '', false, id: user.id),
          ),
    );
    if (!ref.mounted || ref.read(accountSessionProvider)?.id != me) {
      throw const AccountFailure(NetworkFailureType.cancelled);
    }
    ref.read(chatSessionProvider(workspaceId).notifier).open(row);
    ref.invalidate(chatDirectoryProvider);
  }

  /// Gives someone who has joined a task, on the first project shared with
  /// them when there is one, as the web's Assign task does.
  Future<TaskItem> assign(Collaborator person, String title, DateTime due) {
    final user = person.user;
    if (user == null || person.pending) {
      throw const AccountFailure(NetworkFailureType.notFound);
    }
    if (title.trim().isEmpty) {
      throw const AccountFailure(NetworkFailureType.validation);
    }
    final project = person.access
        .where((a) => a.item.type == ShareTarget.project)
        .firstOrNull
        ?.item
        .id;
    return ref.read(createTaskProvider)(
      TaskDraft(
        title: title.trim(),
        description: '',
        type: project == null ? TaskType.standalone : TaskType.project,
        assignee: TaskPerson(user.id, person.name),
        due: due,
        priority: TaskPriority.medium,
        confidential: false,
        projectId: project,
      ),
    );
  }

  List<String> _codes(Set<ClientPermission> permissions) => [
    for (final p in ClientPermission.values)
      if (permissions.contains(p)) p.name,
  ];

  Future<void> _act(ShareItem item, Map<String, Object?> change) =>
      _run(() => _update(item, change));

  Future<void> _update(ShareItem item, Map<String, Object?> change) =>
      guardSession(
        ref,
        () => _repository.update(workspaceId, item.id, change, type: item.type),
      );

  /// Runs one change at a time, then reloads the list and the Clients page.
  Future<void> _run(Future<void> Function() change) async {
    if (_saving) throw const AccountFailure(NetworkFailureType.conflict);
    _saving = true;
    final keepAlive = ref.keepAlive();
    try {
      await change();
    } finally {
      _saving = false;
      if (ref.mounted) {
        ref.invalidate(clientCollaboratorsProvider(workspaceId));
        final people = await AsyncValue.guard(
          () => guardSession(ref, () => _repository.people(workspaceId)),
        );
        if (ref.mounted && people.hasValue) state = people;
      }
      keepAlive.close();
    }
  }
}
