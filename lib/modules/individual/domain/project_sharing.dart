import '../../workspace/domain/local_workspace.dart';
import 'client_stage.dart';

enum ShareLevel { none, view, comment, edit }

enum ClientPermission { progress, timeline, files, invoices, comment }

typedef ShareProject = ({String id, String name});

typedef ClientIdentity = ({String id, String name, String? photo});

class ProjectAccessEntry {
  const ProjectAccessEntry({
    required this.id,
    required this.email,
    required this.user,
    required this.level,
    required this.pending,
    required this.isClient,
    required this.permissions,
  });

  final String id, email;
  final ClientIdentity? user;
  final ShareLevel level;
  final bool pending, isClient;
  final Set<ClientPermission> permissions;

  String get name => user?.name.isNotEmpty == true ? user!.name : email;
}

class ProjectAccess {
  const ProjectAccess({
    required this.project,
    required this.ownerId,
    required this.linkLevel,
    required this.entries,
  });

  final ShareProject project;
  final String ownerId;
  final ShareLevel linkLevel;
  final List<ProjectAccessEntry> entries;
}

typedef SharedProject = ({ShareProject project, ShareLevel level});

class ClientCollaborator {
  const ClientCollaborator({
    required this.email,
    required this.user,
    required this.pending,
    required this.projects,
  });

  final String email;
  final ClientIdentity? user;
  final bool pending;
  final List<SharedProject> projects;
}

class ClientDirectoryEntry {
  const ClientDirectoryEntry({this.record, this.collaborator});

  final WorkspaceRecord? record;
  final ClientCollaborator? collaborator;

  String get key =>
      record?.id ?? 'share:${normalizeClientEmail(collaborator!.email)}';
  String get email => collaborator?.email ?? record?.fields['email'] ?? '';
  String get title =>
      record?.title ??
      (collaborator?.user?.name.isNotEmpty == true
          ? collaborator!.user!.name
          : email);
  String get notes => record?.notes ?? (title == email ? '' : email);
  String get stage =>
      record?.stage ?? (collaborator?.pending == true ? 'invited' : 'active');
  String? get chatUserId {
    final user = collaborator?.user;
    if (collaborator?.pending == false && user != null) return user.id;
    return record?.fields['memberId'];
  }
}

String normalizeClientEmail(String email) => email.trim().toLowerCase();

List<ClientDirectoryEntry> mergeClientDirectory(
  List<WorkspaceRecord> records,
  List<ClientCollaborator> collaborators,
) {
  final unmatched = [...collaborators];
  ClientCollaborator? match(WorkspaceRecord record) {
    final member = record.fields['memberId'];
    final email = normalizeClientEmail(record.fields['email'] ?? '');
    final matches = unmatched.where((person) {
      if (member != null && person.user != null) {
        return member == person.user!.id;
      }
      return email.isNotEmpty && email == normalizeClientEmail(person.email);
    }).toList();
    if (matches.length != 1) return null;
    final person = matches.single;
    unmatched.remove(person);
    return person;
  }

  return [
    for (final record in records)
      ClientDirectoryEntry(record: record, collaborator: match(record)),
    for (final person in unmatched) ClientDirectoryEntry(collaborator: person),
  ];
}

/// What a share is on: a project or a task.
enum ShareTarget { project, task }

/// Something to share: a project or a task, by id and name.
typedef ShareItem = ({ShareTarget type, String id, String name});

/// One project or task a collaborator can open, and at what level.
typedef CollaboratorAccess = ({
  String entryId,
  ShareItem item,
  ShareLevel level,
});

/// Someone I work with, from `list-collaborators`: a workspace member or an
/// invited person, with everything shared with them.
class Collaborator {
  const Collaborator({
    required this.email,
    required this.user,
    required this.pending,
    required this.isClient,
    required this.permissions,
    required this.access,
  });

  final String email;
  final ClientIdentity? user;
  final bool pending, isClient;

  /// What a client can see on what's shared with them.
  final Set<ClientPermission> permissions;
  final List<CollaboratorAccess> access;

  String get name => user?.name.isNotEmpty == true ? user!.name : email;

  /// The highest level across what's shared, as the web's badge shows it.
  ShareLevel get topLevel => access.any((a) => a.level == ShareLevel.edit)
      ? ShareLevel.edit
      : access.any((a) => a.level == ShareLevel.comment)
      ? ShareLevel.comment
      : ShareLevel.view;
}
