import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sabi_pipu_tms/modules/individual/application/collaborators_controller.dart';
import 'package:sabi_pipu_tms/modules/individual/application/project_sharing_controller.dart';
import 'package:sabi_pipu_tms/modules/individual/data/project_sharing_repository.dart';
import 'package:sabi_pipu_tms/modules/individual/domain/project_sharing.dart';

import 'support/project_sharing_fixture.dart';

void main() {
  late SharingTransport transport;
  late ProviderContainer c;
  CollaboratorsController people() =>
      c.read(collaboratorsProvider('solo').notifier);
  Future<List<Collaborator>> load() =>
      c.read(collaboratorsProvider('solo').future);

  setUp(() {
    transport = SharingTransport();
    c = sharingContainer(transport);
    c.listen(collaboratorsProvider('solo'), (_, _) {});
  });

  CollaboratorInvite invite({
    CollaboratorRole role = CollaboratorRole.member,
    List<String> emails = const ['New@Example.test'],
    String? projectId = 'project-1',
    Set<ClientPermission> permissions = const {},
    String message = '',
  }) => (
    role: role,
    emails: emails,
    projectId: projectId,
    level: ShareLevel.comment,
    permissions: permissions,
    message: message,
  );

  test('the list has every member and client with their access', () async {
    final list = await load();
    expect(transport.reads.first.$1, '/share/list-collaborators/solo/');
    final client = list.firstWhere((p) => p.isClient);
    expect((client.name, client.pending), ('Ada Client', false));
    expect(client.permissions, {ClientPermission.progress});
    expect(client.access.single.entryId, 'entry-1');
    expect(client.access.single.item, (
      type: ShareTarget.project,
      id: 'project-1',
      name: 'Website',
    ));
    final member = list.firstWhere((p) => !p.isClient);
    expect((member.name, member.user), ('member@example.test', null));
    expect(member.access, isEmpty);
    expect(filterCollaborators(list, CollaboratorFilter.client, ''), [client]);
    expect(filterCollaborators(list, CollaboratorFilter.all, 'websi'), [
      client,
    ]);
  });

  test('a team member invite sends the role, level and message', () async {
    await load();
    final sent = await people().invite(invite(message: '  Hi there '));
    expect(sent, 1);
    expect(
      transport.writes.single.$1,
      '/share/update-access/project/project-1/',
    );
    expect(transport.writes.single.$2, {
      'action': 'invite',
      'emails': ['new@example.test'],
      'role': 'member',
      'level': 'comment',
      'message': 'Hi there',
    });
    // The list reloads with the new person.
    expect((await load()).map((p) => p.email), contains('new@example.test'));
  });

  test('a client invite sends what they see and a matching level', () async {
    await load();
    await people().invite(
      invite(
        role: CollaboratorRole.client,
        permissions: {ClientPermission.timeline, ClientPermission.progress},
      ),
    );
    await people().invite(
      invite(
        role: CollaboratorRole.client,
        emails: ['b@example.test'],
        permissions: {ClientPermission.comment},
      ),
    );
    final [first, second] = [
      for (final w in transport.writes) w.$2 as Map<String, Object?>,
    ];
    expect(first, {
      'action': 'invite',
      'emails': ['new@example.test'],
      'role': 'client',
      'level': 'view',
      'client_can': ['progress', 'timeline'],
    });
    expect(second['level'], 'comment');
    expect(second['client_can'], ['comment']);
  });

  test('an invite needs an email and a project', () async {
    await load();
    await expectLater(
      people().invite(invite(emails: [' '])),
      throwsA(CollaboratorInviteError.noEmail),
    );
    await expectLater(
      people().invite(invite(projectId: null)),
      throwsA(CollaboratorInviteError.noProject),
    );
    await expectLater(
      people().invite(invite(emails: ['not-an-email'])),
      throwsA(SharingInputError.email),
    );
    expect(transport.writes, isEmpty);
  });

  test('levels, removal and what a client sees go to each entry', () async {
    final client = (await load()).firstWhere((p) => p.isClient);
    final access = client.access.single;
    await people().setLevel(access, ShareLevel.edit);
    await people().setPermissions(client, {
      ClientPermission.files,
      ClientPermission.progress,
    });
    await people().remove(access);
    expect(
      [for (final w in transport.writes) w.$2],
      [
        {'action': 'set_level', 'entry_id': 'entry-1', 'level': 'edit'},
        {
          'action': 'set_client',
          'entry_id': 'entry-1',
          'client_can': ['progress', 'files'],
        },
        {'action': 'remove', 'entry_id': 'entry-1'},
      ],
    );
    expect((await load()).where((p) => p.isClient), isEmpty);
  });

  test('a task share reads and writes the task\'s access', () async {
    final repository = c.read(projectSharingRepositoryProvider);
    final saved = await repository.update('solo', 'task-1', {
      'action': 'set_link',
      'level': 'view',
    }, type: ShareTarget.task);
    expect(transport.writes.single.$1, '/share/update-access/task/task-1/');
    expect(saved.project, (id: 'task-1', name: 'Logo draft'));
    expect(await repository.tasks('solo'), isEmpty);
    expect(transport.reads.last.$2, {'page_size': 50});
  });

  test('the share dialog invites only new people, without a role', () async {
    final key = (
      workspaceId: 'solo',
      projectId: 'project-1',
      type: ShareTarget.project,
    );
    c.listen(projectSharingProvider(key), (_, _) {});
    await c.read(projectSharingProvider(key).future);
    final sharing = c.read(projectSharingProvider(key).notifier);
    await expectLater(
      sharing.inviteMembers(['CLIENT@example.test', ''], ShareLevel.view),
      throwsA(SharingInputError.alreadyInvited),
    );
    final sent = await sharing.inviteMembers([
      'client@example.test',
      'new@example.test',
      '',
    ], ShareLevel.edit);
    expect(sent, 1);
    expect(transport.writes.single.$2, {
      'action': 'invite',
      'emails': ['new@example.test'],
      'level': 'edit',
    });
  });

  test('typed text splits into emails and what is left', () {
    final split = splitInviteEmails(' A@x.io, b@y.io;nope  a@x.io ');
    expect(split.emails, ['a@x.io', 'b@y.io']);
    expect(split.rest, 'nope');
  });
}
