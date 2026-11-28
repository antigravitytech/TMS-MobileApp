import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/environment.dart';
import '../../../core/network/api_response.dart';
import '../../authentication/application/account_session.dart';
import '../../authentication/domain/account.dart';
import '../../chat/application/chat_session.dart';
import '../../chat/data/chat_directory.dart';
import '../../chat/data/chat_repository.dart';
import '../../home/application/live_home.dart';
import '../../workspace/domain/workspace_kind.dart';
import '../data/project_sharing_repository.dart';
import '../domain/project_sharing.dart';
import 'clients_controller.dart';
import 'project_sharing_controller.dart';

final clientCollaboratorsProvider = FutureProvider.autoDispose
    .family<List<ClientCollaborator>, String>(
      (ref, id) => guardSession(
        ref,
        () => ref.watch(projectSharingRepositoryProvider).collaborators(id),
      ),
      retry: (_, _) => null,
    );

final clientDirectoryProvider = Provider.autoDispose
    .family<List<ClientDirectoryEntry>, String>((ref, id) {
      final records = ref.watch(
        clientRecordsProvider((id, WorkspaceSection.clients)),
      );
      if (!ref.watch(environmentProvider).isLive) {
        return mergeClientDirectory(records, const []);
      }
      final people =
          ref.watch(clientCollaboratorsProvider(id)).value ?? const [];
      final updates = ref.watch(projectShareUpdatesProvider(id));
      return mergeClientDirectory(
        records,
        _withUpdates(people, updates.values),
      );
    });

List<ClientCollaborator> _withUpdates(
  List<ClientCollaborator> people,
  Iterable<ProjectAccess> updates,
) {
  final result = {
    for (final person in people) normalizeClientEmail(person.email): person,
  };
  for (final access in updates) {
    for (final item in result.entries.toList()) {
      final person = item.value;
      final projects = person.projects
          .where((p) => p.project.id != access.project.id)
          .toList();
      if (projects.isEmpty) {
        result.remove(item.key);
      } else {
        result[item.key] = ClientCollaborator(
          email: person.email,
          user: person.user,
          pending: person.pending,
          projects: projects,
        );
      }
    }
    for (final entry in access.entries.where((entry) => entry.isClient)) {
      final email = normalizeClientEmail(entry.email);
      final existing = result[email];
      result[email] = ClientCollaborator(
        email: entry.email,
        user: entry.user ?? existing?.user,
        pending: entry.pending && (existing?.pending ?? true),
        projects: [
          ...?existing?.projects,
          (project: access.project, level: entry.level),
        ],
      );
    }
  }
  return result.values.toList(growable: false);
}

enum ClientMessageUnavailable implements Exception { missingAccount, self }

final openClientChatProvider = Provider.autoDispose
    .family<Future<void> Function(ClientDirectoryEntry), String>((
      ref,
      workspaceId,
    ) {
      return (client) async {
        final userId = client.chatUserId;
        if (userId == null) throw ClientMessageUnavailable.missingAccount;
        final me = ref.read(accountSessionProvider)?.id;
        if (userId == me) throw ClientMessageUnavailable.self;
        if (ref.read(activeLiveWorkspaceProvider)?.id != workspaceId ||
            me == null) {
          throw const AccountFailure(NetworkFailureType.forbidden);
        }
        final row = await guardSession(
          ref,
          () => ref
              .read(chatRepositoryProvider)
              .startDirect(
                ChatContact('', 'a1', client.title, '', false, id: userId),
              ),
        );
        if (!ref.mounted ||
            ref.read(activeLiveWorkspaceProvider)?.id != workspaceId ||
            ref.read(accountSessionProvider)?.id != me) {
          throw const AccountFailure(NetworkFailureType.cancelled);
        }
        ref.read(chatSessionProvider(workspaceId).notifier).open(row);
        ref.invalidate(chatDirectoryProvider);
      };
    });
