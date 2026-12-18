import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sabi_pipu_tms/core/network/api_response.dart';
import 'package:sabi_pipu_tms/core/network/network_calls_repository.dart';
import 'package:sabi_pipu_tms/modules/authentication/domain/account.dart';
import 'package:sabi_pipu_tms/modules/chat/application/chat_groups.dart';
import 'package:sabi_pipu_tms/modules/chat/data/chat_repository.dart';
import 'package:sabi_pipu_tms/modules/chat/domain/chat_models.dart';

void main() {
  late _Transport transport;
  late LiveChatRepository chat;

  setUp(() {
    transport = _Transport();
    chat = LiveChatRepository(
      transport,
      workspace: AccountWorkspace.fromJson({
        'id': 'ws',
        'name': 'Fixture Company',
        'kind': 'business',
        'approval_status': 'approved',
      }),
      me: 'me',
    );
  });

  test('groups list with my role, and the detail carries channels', () async {
    final groups = await chat.groups();
    expect(transport.calls.single, 'get /chat/list-groups/ws/');
    final g = groups.single;
    expect(
      (g.name, g.glyph, g.private, g.member, g.owner),
      ('Tech Team', 'TT', false, true, true),
    );
    expect((g.memberCount, g.channelCount, g.unread), (5, 2, 3));

    final detail = await chat.group('g1');
    expect(detail.channels.single.name, 'Tech Team › General');
    expect(detail.channels.single.kind, 'channel');
    expect(detail.members.single, (
      membershipId: 'gm1',
      userId: 'u1',
      name: 'Ada Obi',
      role: ChatGroupRole.owner,
      photo: null,
    ));
  });

  test('group and channel changes send the documented bodies', () async {
    await chat.createGroup((
      name: 'Design Team',
      description: '',
      private: true,
      allowMemberChannels: false,
      memberIds: ['u2'],
    ));
    await chat.joinGroup('g1');
    await chat.addGroupMembers('g1', ['u3']);
    await chat.setGroupMemberRole('g1', 'gm1', ChatGroupRole.member);
    await chat.removeGroupMember('g1', 'gm1');
    await chat.createChannel('g1', (
      name: 'design-review',
      description: '',
      private: true,
      memberIds: ['u2'],
    ));
    expect(transport.calls, [
      'post /chat/create-group/ws/',
      'post /chat/join-group/g1/',
      'post /chat/add-group-member/g1/',
      'patch /chat/set-group-member-role/g1/gm1/',
      'delete /chat/remove-group-member/g1/gm1/',
      'post /chat/create-channel/g1/',
    ]);
    expect(transport.bodies[0], {
      'name': 'Design Team',
      'description': '',
      'color': chatGroupColor('Design Team'),
      'glyph': 'DT',
      'privacy': 'private',
      'allow_member_channels': false,
      'members': [
        {'user_id': 'u2', 'role': 'member'},
      ],
    });
    expect(transport.bodies[2], {
      'user_ids': ['u3'],
      'role': 'member',
    });
    expect(transport.bodies[3], {'role': 'member'});
    expect(transport.bodies[5], {
      'name': 'design-review',
      'description': '',
      'is_private': true,
      'member_ids': ['u2'],
    });
  });

  test('linked tasks and channel thread replies', () async {
    final tasks = await chat.linkedTasks('c1');
    expect(tasks.single.reference, 'TK-9');
    await chat.send(
      'c1',
      const ChatOutgoing('Yes', threadRootId: 'm1', alsoToChannel: true),
    );
    final form = transport.bodies.last! as FormData;
    expect(
      {for (final f in form.fields) f.key: f.value},
      {'body': 'Yes', 'thread_root_id': 'm1', 'also_send_to_channel': 'true'},
    );
  });

  test('forms need a name, and a new group needs someone else', () {
    ChatGroupDraft draft(String name, List<String> ids) => (
      name: name,
      description: '',
      private: false,
      allowMemberChannels: true,
      memberIds: ids,
    );
    expect(
      chatGroupError(draft(' ', ['u2']), creating: true),
      'chat.groups.need_name',
    );
    expect(
      chatGroupError(draft('Ops', []), creating: true),
      'chat.groups.need_member',
    );
    expect(chatGroupError(draft('Ops', []), creating: false), isNull);
    expect(
      chatChannelError((
        name: 'x',
        description: '',
        private: true,
        memberIds: [],
      )),
      'chat.groups.need_member',
    );
    expect(chatGroupGlyph('operations'), 'OP');
  });
}

final _ada = {
  'id': 'u1',
  'email': 'ada@example.test',
  'first_name': 'Ada',
  'last_name': 'Obi',
};

Map<String, dynamic> _group({bool detail = false}) => {
  'id': 'g1',
  'name': 'Tech Team',
  'glyph': 'TT',
  'color': '#66c0c0',
  'privacy': 'public',
  'allow_member_channels': true,
  'my_role': 'owner',
  'is_member': true,
  'member_count': 5,
  'channel_count': 2,
  'unread_count': 3,
  if (detail) ...{
    'channels': [
      {'id': 'ch1', 'title': 'General', 'unread_count': 0},
    ],
    'members': [
      {'id': 'gm1', 'user': _ada, 'role': 'owner'},
    ],
  },
};

class _Transport implements NetworkCallsRepository {
  final calls = <String>[];
  final bodies = <Object?>[];

  ApiResponse<T> _ok<T>(String verb, String path, Object? data, Object body) {
    calls.add('$verb $path');
    bodies.add(data);
    return ApiResponse<T>.success(body as T);
  }

  @override
  Future<ApiResponse<T>> get<T>(
    String path, {
    Object? data,
    Map<String, dynamic>? queryParameters,
    bool withToken = true,
    CancelToken? cancelToken,
    bool logResponse = false,
    void Function(int, int)? onReceiveProgress,
    ResponseType? responseType,
  }) async => _ok('get', path, data, switch (path) {
    '/chat/list-groups/ws/' => {
      'items': [_group()],
    },
    '/chat/get-group/g1/' => _group(detail: true),
    '/chat/list-linked-tasks/c1/' => {
      'items': [
        {'id': 't9', 'reference': 'TK-9', 'title': 'Book', 'status': 'pending'},
      ],
    },
    _ => fail('Unexpected read $path'),
  });

  @override
  Future<ApiResponse<T>> post<T>(
    String path, {
    Object? data,
    Map<String, dynamic>? queryParameters,
    bool withToken = true,
    CancelToken? cancelToken,
    bool logResponse = false,
    void Function(int, int)? onSendProgress,
    void Function(int, int)? onReceiveProgress,
    ResponseType? responseType,
  }) async => _ok(
    'post',
    path,
    data,
    path.startsWith('/chat/send-message/')
        ? {
            'message': {
              'id': 'm2',
              'type': 'text',
              'body': 'Yes',
              'sender': {'id': 'me', 'first_name': 'Me', 'last_name': ''},
              'created_at': '2026-11-30T08:00:00Z',
            },
          }
        : path.startsWith('/chat/create-channel/')
        ? {'id': 'ch2', 'kind': 'channel', 'title': 'design-review'}
        : _group(detail: true),
  );

  @override
  Future<ApiResponse<T>> patch<T>(
    String path, {
    Object? data,
    Map<String, dynamic>? queryParameters,
    bool withToken = true,
    CancelToken? cancelToken,
    bool logResponse = false,
  }) async => _ok('patch', path, data, <String, dynamic>{});

  @override
  Future<ApiResponse<T>> delete<T>(
    String path, {
    Object? data,
    Map<String, dynamic>? queryParameters,
    bool withToken = true,
    CancelToken? cancelToken,
    bool logResponse = false,
  }) async => _ok('delete', path, data, <String, dynamic>{});

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
