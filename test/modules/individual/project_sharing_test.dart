import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sabi_pipu_tms/core/network/api_response.dart';
import 'package:sabi_pipu_tms/core/network/network_calls_repository.dart';
import 'package:sabi_pipu_tms/modules/authentication/domain/account.dart';
import 'package:sabi_pipu_tms/modules/chat/application/chat_session.dart';
import 'package:sabi_pipu_tms/modules/individual/application/client_directory.dart';
import 'package:sabi_pipu_tms/modules/individual/application/individual_space.dart';
import 'package:sabi_pipu_tms/modules/individual/application/project_sharing_controller.dart';
import 'package:sabi_pipu_tms/modules/individual/data/project_sharing_repository.dart';
import 'package:sabi_pipu_tms/modules/individual/domain/project_sharing.dart';

import 'support/project_sharing_fixture.dart';

void main() {
  late SharingTransport transport;
  late ProviderContainer container;
  final directory = clientDirectoryProvider('solo');
  final sharing = projectSharingProvider(sharingKey);

  setUp(() {
    transport = SharingTransport();
    container = sharingContainer(transport);
  });

  Future<void> loadDirectory() async {
    container.listen(directory, (_, _) {});
    await Future.wait([
      container.read(individualSpaceProvider('solo').future),
      container.read(clientCollaboratorsProvider('solo').future),
    ]);
  }

  Future<ProjectSharingController> openAccess() async {
    container.listen(sharing, (_, _) {});
    await container.read(sharing.future);
    return container.read(sharing.notifier);
  }

  test('mock sharing makes no transport calls', () async {
    final mock = ProviderContainer.test(
      overrides: [
        networkCallsRepositoryProvider.overrideWith(
          (_) => fail('Mock contacted network'),
        ),
      ],
    );
    mock.listen(projectSharingRepositoryProvider, (_, _) {});
    final repository = mock.read(projectSharingRepositoryProvider);
    expect(await repository.collaborators('solo'), isEmpty);
    expect(await repository.projects('solo'), isEmpty);
  });

  test('directory merges by account ID without matching names', () async {
    await loadDirectory();
    final rows = container.read(directory);
    expect(rows.map((entry) => entry.title), ['Studio contact', 'Ada Client']);
    expect(rows.first.email, 'client@example.test');
    expect(rows.first.chatUserId, sharingUser);
    expect(rows.first.collaborator?.projects.single.project.id, 'project-1');
    expect(rows.last.chatUserId, isNull);
  });

  test(
    'the project picker loads paginated projects without milestones',
    () async {
      final provider = sharingProjectsProvider('solo');
      container.listen(provider, (_, _) {});
      final projects = await container.read(provider.future);
      expect(projects.map((item) => item.name), ['Website', 'Brand']);
      expect(transport.reads.map((request) => request.$1), [
        '/project/list-projects/solo/',
        '/project/list-projects/solo/',
      ]);
      expect(transport.reads.map((request) => request.$2?['page']), [1, 2]);
    },
  );

  test(
    'owner manages invites and permissions from returned project snapshots',
    () async {
      await loadDirectory();
      final controller = await openAccess();
      expect(container.read(sharing).requireValue.canManage, isTrue);
      await expectLater(
        controller.invite('bad address', ShareLevel.view, {}),
        throwsA(SharingInputError.email),
      );
      await expectLater(
        controller.invite(' Client@Example.Test ', ShareLevel.view, {}),
        throwsA(SharingInputError.alreadyInvited),
      );
      expect(transport.writes, isEmpty);
      await controller.invite(' New@Example.Test ', ShareLevel.view, {
        ClientPermission.progress,
        ClientPermission.files,
      });
      expect(
        transport.writes.single.$1,
        '/share/update-access/project/project-1/',
      );
      expect(transport.writes.single.$2, {
        'action': 'invite',
        'emails': ['new@example.test'],
        'level': 'view',
        'role': 'client',
        'client_can': ['progress', 'files'],
      });
      final invited = container.read(directory).last;
      expect(invited.stage, 'invited');
      expect(invited.chatUserId, isNull);
      final entry = container.read(sharing).requireValue.access.entries.last;
      await controller.setLevel(entry, ShareLevel.comment);
      await controller.setPermissions(entry, {ClientPermission.timeline});
      await controller.setLink(ShareLevel.view);
      await controller.resend(entry);
      final updated = container.read(sharing).requireValue.access;
      expect(updated.linkLevel, ShareLevel.view);
      expect(updated.entries.last.level, ShareLevel.comment);
      expect(updated.entries.last.permissions, {ClientPermission.timeline});
      expect(transport.writes.map((request) => request.$2).skip(1), [
        {'action': 'set_level', 'entry_id': 'entry-2', 'level': 'comment'},
        {
          'action': 'set_client',
          'entry_id': 'entry-2',
          'client_can': ['timeline'],
        },
        {'action': 'set_link', 'level': 'view'},
        {'action': 'resend', 'entry_id': 'entry-2'},
      ]);
      await controller.remove(entry);
      expect(transport.writes.last.$2, {
        'action': 'remove',
        'entry_id': 'entry-2',
      });
      expect(
        container.read(directory).map((row) => row.email),
        isNot(contains('new@example.test')),
      );
      expect(
        transport.reads.where((request) => request.$1.startsWith('/share/')),
        hasLength(2),
      );
    },
  );

  test('workspace member has read-only access and admin can manage', () async {
    transport.owner = 'someone';
    final controller = await openAccess();
    expect(container.read(sharing).requireValue.canManage, isFalse);
    await expectLater(
      controller.setLink(ShareLevel.edit),
      throwsA(_accountFailure(NetworkFailureType.forbidden)),
    );
    expect(transport.writes, isEmpty);
    transport.role = 'admin';
    controller.retry();
    expect((await container.read(sharing.future)).canManage, isTrue);
  });

  test(
    'reads and writes report typed failures and retain the last access',
    () async {
      transport.malformedAccess = true;
      container.listen(sharing, (_, _) {});
      await expectLater(
        container.read(sharing.future),
        throwsA(_accountFailure(NetworkFailureType.invalidResponse)),
      );
      final controller = container.read(sharing.notifier);
      transport.malformedAccess = false;
      controller.retry();
      final initial = await container.read(sharing.future);
      transport.writeFailure = NetworkFailureType.connection;
      await expectLater(
        controller.setLink(ShareLevel.edit),
        throwsA(_accountFailure(NetworkFailureType.connection)),
      );
      expect(container.read(sharing).requireValue, initial);
    },
  );

  test('client chat uses linked user ID and needs no inbox request', () async {
    await loadDirectory();
    final chat = openClientChatProvider('solo');
    container.listen(chat, (_, _) {});
    final open = container.read(chat);
    final [linked, unlinked] = container.read(directory);
    await expectLater(
      open(unlinked),
      throwsA(ClientMessageUnavailable.missingAccount),
    );
    expect(transport.writes, isEmpty);
    await open(linked);
    expect(transport.writes.single.$1, '/chat/start-dm/solo/');
    expect(transport.writes.single.$2, {'user_id': sharingUser});
    expect(container.read(chatSessionProvider('solo')).selected?.id, 'dm-1');
    expect(
      transport.reads.any((request) => request.$1.startsWith('/chat/')),
      isFalse,
    );
  });
}

Matcher _accountFailure(NetworkFailureType type) =>
    isA<AccountFailure>().having((failure) => failure.type, 'type', type);
