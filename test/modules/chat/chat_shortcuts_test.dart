import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sabi_pipu_tms/core/config/environment.dart';
import 'package:sabi_pipu_tms/core/services/share_target_service.dart';
import 'package:sabi_pipu_tms/modules/authentication/application/account_session.dart';
import 'package:sabi_pipu_tms/modules/authentication/domain/account.dart';
import 'package:sabi_pipu_tms/modules/chat/application/chat_shortcuts.dart';
import 'package:sabi_pipu_tms/modules/chat/data/chat_repository.dart';
import 'package:sabi_pipu_tms/modules/chat/domain/chat_models.dart';
import 'package:sabi_pipu_tms/modules/home/application/live_home.dart';

import '../../support/fake_share_target.dart';

final _workspace = AccountWorkspace.fromJson({
  'id': 'ws',
  'name': 'Fixture Company',
  'kind': 'business',
  'approval_status': 'approved',
});

ChatRow _row(
  String id, {
  String kind = 'dm',
  int minute = 0,
  String last = 'm1',
  bool blocked = false,
}) => ChatRow(
  initials: 'TB',
  color: 'a1',
  name: kind == 'dm' ? 'Tunde $id' : 'Group $id',
  id: id,
  kind: kind,
  at: DateTime(2026, 12, 1, 9, minute),
  lastMessageId: last,
  blockedByMe: blocked,
);

ChatDirectory _inbox(List<ChatRow> recent, {List<ChatRow> tasks = const []}) =>
    ChatDirectory.live(
      workspace: 'ws',
      name: 'Fixture Company',
      pinned: null,
      tasks: tasks,
      recent: recent,
      groups: const [],
      request: null,
    );

class _Repository implements ChatRepository {
  final loaded = <String>[];

  @override
  Future<ChatRow> conversation(String id, {required String workspaceId}) async {
    loaded.add('$workspaceId:$id');
    return _row(id, kind: 'group');
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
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
        activeLiveWorkspaceProvider.overrideWithValue(_workspace),
        chatShortcutAvatarProvider.overrideWithValue((row) async => 'png'),
      ],
    );
    c.listen(chatShortcutsProvider, (_, _) {});
    return c;
  }

  setUp(() {
    platform = FakeShareTarget();
    repository = _Repository();
  });

  test('the inbox offers its newest people and groups, newest last', () async {
    final shortcuts = container().read(chatShortcutsProvider);
    final rows = [
      for (var i = 0; i < 10; i++) _row('c$i', minute: i),
      _row('g1', kind: 'group', minute: 30),
      _row('blocked', minute: 40, blocked: true),
    ];
    await shortcuts.syncInbox(
      _inbox(rows, tasks: [_row('t1', kind: 'task', minute: 50)]),
    );
    expect(platform.calls, [
      for (final id in ['c3', 'c4', 'c5', 'c6', 'c7', 'c8', 'c9'])
        'publish ws:$id Tunde|Tunde $id png',
      'publish ws:g1 Group g1|Group g1 png group',
    ]);

    // Unchanged chats aren't published again; a new message ranks one up.
    platform.calls.clear();
    rows[4] = _row('c4', minute: 59, last: 'm2');
    await shortcuts.syncInbox(_inbox(rows));
    expect(platform.calls, ['publish ws:c4 Tunde|Tunde c4 png']);
  });

  test('chats that leave the inbox or get blocked are withdrawn', () async {
    final shortcuts = container().read(chatShortcutsProvider);
    await shortcuts.syncInbox(_inbox([_row('a'), _row('b'), _row('c')]));
    platform.calls.clear();
    await shortcuts.syncInbox(_inbox([_row('a'), _row('c', blocked: true)]));
    expect(platform.calls, unorderedEquals(['remove ws:b', 'remove ws:c']));

    platform.calls.clear();
    await shortcuts.forget('a');
    expect(platform.calls, ['remove ws:a']);
  });

  test(
    'a message ranks its chat up once, loading chats not yet seen',
    () async {
      final shortcuts = container().read(chatShortcutsProvider);
      await shortcuts.touch('c9', workspaceId: 'ws', messageId: 'm1');
      await shortcuts.touch('c9', workspaceId: 'ws', messageId: 'm1');
      await shortcuts.touch('c9', messageId: 'm2');
      expect(repository.loaded, ['ws:c9']);
      expect(platform.calls, [
        'publish ws:c9 Group c9|Group c9 png group',
        'publish ws:c9 Group c9|Group c9 png group',
      ]);
    },
  );

  test('another account starts with an empty share sheet', () async {
    final c = container();
    final session = c.read(accountSessionProvider.notifier);
    const ada = Account(
      id: 'ada',
      email: 'ada@example.com',
      firstName: 'Ada',
      lastName: 'Obi',
      verified: true,
    );
    session.update(ada);
    session.update(ada);
    expect(platform.calls, isEmpty);
    session.update(
      const Account(
        id: 'bola',
        email: 'bola@example.com',
        firstName: 'Bola',
        lastName: 'Ade',
        verified: true,
      ),
    );
    await Future<void>.delayed(Duration.zero);
    expect(platform.calls, ['clear']);
  });

  test('local previews publish nothing', () async {
    final shortcuts = container(live: false).read(chatShortcutsProvider);
    await shortcuts.syncInbox(_inbox([_row('a')]));
    await shortcuts.touch('a', messageId: 'm2');
    expect(platform.calls, isEmpty);
  });
}
