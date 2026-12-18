import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sabi_pipu_tms/core/config/environment.dart';
import 'package:sabi_pipu_tms/core/network/api_response.dart';
import 'package:sabi_pipu_tms/core/services/share_target_service.dart';
import 'package:sabi_pipu_tms/modules/authentication/application/account_session.dart';
import 'package:sabi_pipu_tms/modules/authentication/domain/account.dart';
import 'package:sabi_pipu_tms/modules/chat/application/chat_shortcuts.dart';
import 'package:sabi_pipu_tms/modules/chat/data/chat_repository.dart';
import 'package:sabi_pipu_tms/modules/chat/domain/chat_models.dart';
import 'package:sabi_pipu_tms/modules/home/application/live_home.dart';
import 'package:sabi_pipu_tms/modules/share/application/incoming_share.dart';
import 'package:sabi_pipu_tms/modules/share/application/share_flow.dart';

import '../../support/fake_share_target.dart';

AccountWorkspace _workspace(String id) => AccountWorkspace.fromJson({
  'id': id,
  'name': 'Company $id',
  'kind': 'business',
  'approval_status': 'approved',
});

SharePayload _share(
  String id, {
  String? contact,
  List<String> files = const [],
}) => SharePayload(
  id: id,
  contactId: contact,
  text: 'Agenda for $id',
  files: [
    for (final name in files)
      SharedFile(
        path: '/cache/shared_content/$id/$name',
        name: name,
        mimeType: 'application/pdf',
        size: 10,
      ),
  ],
);

class _Repository implements ChatRepository {
  Object? failure;
  String kind = 'dm';

  @override
  Future<ChatRow> conversation(String id, {required String workspaceId}) async {
    if (failure case final error?) throw error;
    return ChatRow(
      initials: 'TB',
      color: 'a1',
      name: 'Tunde',
      id: id,
      kind: kind,
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late FakeShareTarget platform;
  late _Repository repository;

  ProviderContainer container({bool live = true}) {
    final c = ProviderContainer.test(
      overrides: [
        environmentProvider.overrideWithValue(
          AppEnvironment(source: live ? DataSource.live : DataSource.mock),
        ),
        shareTargetServiceProvider.overrideWithValue(platform),
        chatRepositoryProvider.overrideWithValue(repository),
        accountWorkspacesProvider.overrideWith(
          (ref) async => [_workspace('ws1'), _workspace('ws2')],
        ),
        activeLiveWorkspaceProvider.overrideWithValue(_workspace('ws1')),
      ],
    );
    c.listen(accountWorkspacesProvider, (_, _) {});
    return c;
  }

  setUp(() {
    platform = FakeShareTarget();
    repository = _Repository();
  });

  test('waiting and live shares arrive once; a newer one replaces', () async {
    platform.pending = [
      _share('cold', files: ['a.pdf']),
    ];
    final c = container();
    c.listen(incomingShareProvider, (_, _) {});
    await pumpEventQueue();
    expect(c.read(incomingShareProvider)?.id, 'cold');

    platform.events.add(_share('warm'));
    platform.events.add(_share('warm'));
    platform.events.add(const SharePayload(id: 'empty'));
    await pumpEventQueue();
    expect(c.read(incomingShareProvider)?.id, 'warm');
    // The unsent share's file copies go.
    expect(platform.discarded, ['/cache/shared_content/cold/a.pdf']);

    c.read(incomingShareProvider.notifier).complete('other');
    expect(c.read(incomingShareProvider)?.id, 'warm');
    c.read(incomingShareProvider.notifier).complete('warm');
    expect(c.read(incomingShareProvider), isNull);

    platform.events.add(_share('dropped', files: ['b.pdf']));
    await pumpEventQueue();
    await c.read(incomingShareProvider.notifier).discard();
    expect(c.read(incomingShareProvider), isNull);
    expect(platform.discarded.last, '/cache/shared_content/dropped/b.pdf');
  });

  test('a composer takes its shared draft once', () async {
    final c = container();
    final drafts = c.read(shareDraftProvider.notifier);
    drafts.hand('c1', _share('s1', files: ['Brief.pdf']));
    expect(drafts.take('c2'), isNull);
    final draft = drafts.take('c1');
    expect(draft?.text, 'Agenda for s1');
    expect(draft?.files.single, (
      name: 'Brief.pdf',
      path: '/cache/shared_content/s1/Brief.pdf',
      size: 10,
    ));
    await Future<void>.delayed(Duration.zero);
    expect(drafts.take('c1'), isNull);
  });

  test('a tapped chat opens in its own workspace', () async {
    final c = container();
    await c.read(accountWorkspacesProvider.future);
    final destination = await c
        .read(shareFlowProvider)
        .resolve(_share('s1', contact: 'ws2:c1'));
    expect(destination, isA<ShareToConversation>());
    destination as ShareToConversation;
    expect(
      (destination.workspaceId, destination.conversationId),
      ('ws2', 'c1'),
    );
    expect(c.read(liveWorkspaceSelectionProvider), 'ws2');
    expect(platform.calls, isEmpty);

    c.read(shareFlowProvider).deliver(_share('s1'), 'c1');
    expect(c.read(shareDraftProvider)?.target, 'c1');
  });

  test('a chat that is gone leaves the share sheet for "Send to"', () async {
    final c = container();
    await c.read(accountWorkspacesProvider.future);
    final flow = c.read(shareFlowProvider);

    repository.failure = const AccountFailure(NetworkFailureType.notFound);
    expect(
      await flow.resolve(_share('s1', contact: 'ws1:c1')),
      isA<ShareToPicker>(),
    );
    expect(
      await flow.resolve(_share('s2', contact: 'gone:c1')),
      isA<ShareToPicker>(),
    );
    expect(platform.calls, ['remove ws1:c1', 'remove gone:c1']);

    // A connection problem keeps the chat; the person picks one instead.
    platform.calls.clear();
    repository.failure = const AccountFailure(NetworkFailureType.connection);
    expect(
      await flow.resolve(_share('s3', contact: 'ws1:c1')),
      isA<ShareToPicker>(),
    );
    expect(platform.calls, isEmpty);

    repository
      ..failure = null
      ..kind = 'task';
    expect(
      await flow.resolve(_share('s4', contact: 'ws1:c1')),
      isA<ShareToPicker>(),
    );
    expect(platform.calls, ['remove ws1:c1']);
    expect(await flow.resolve(_share('s5')), isA<ShareToPicker>());
  });

  test('local previews always choose a chat', () async {
    final c = container(live: false);
    expect(
      await c.read(shareFlowProvider).resolve(_share('s1', contact: 'ws1:c1')),
      isA<ShareToPicker>(),
    );
    expect(ChatShortcuts.parse('ws1:c1'), (
      workspaceId: 'ws1',
      conversationId: 'c1',
    ));
    expect(ChatShortcuts.parse('c1'), isNull);
  });
}
