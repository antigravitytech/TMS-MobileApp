import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sabi_pipu_tms/core/network/api_response.dart';
import 'package:sabi_pipu_tms/core/network/network_calls_repository.dart';
import 'package:sabi_pipu_tms/modules/authentication/domain/account.dart';
import 'package:sabi_pipu_tms/modules/chat/data/chat_repository.dart';
import 'package:sabi_pipu_tms/modules/chat/domain/chat_manage.dart';

typedef _Json = Map<String, dynamic>;

final _tunde = {'id': 'tunde', 'first_name': 'Tunde', 'last_name': 'Bakare'};

_Json _dm({bool blocked = false}) => {
  'id': 'c1',
  'kind': 'dm',
  'workspace_id': 'ws',
  'peer': _tunde,
  'last_message': {
    'id': 'm9',
    'body': 'Morning',
    'created_at': '2026-11-30T08:00:00Z',
  },
  'blocked_by_me': blocked,
  'is_external': false,
};

void main() {
  late _Transport transport;
  late LiveChatManage manage;

  setUp(() {
    transport = _Transport();
    manage = LiveChatManage(
      LiveChatRepository(
        transport,
        workspace: AccountWorkspace.fromJson({
          'id': 'ws',
          'name': 'Fixture Company',
          'kind': 'business',
          'approval_status': 'approved',
        }),
        me: 'me',
      ),
    );
  });

  test('details read members, my rights and the row', () async {
    final info = await manage.info('c1');
    expect(transport.calls.single, 'get /chat/get-conversation/c1/');
    expect(info.canManage, isTrue);
    expect(info.me, 'me');
    expect([for (final m in info.members) m.name], ['Tunde Bakare', 'Dana']);
    expect(info.row.peerId, 'tunde');
    expect(info.row.lastMessageId, 'm9');
    expect(info.row.blockedByMe, isFalse);
  });

  test('the conversation menu sends what the web sends', () async {
    final row = (await manage.info('c1')).row;
    transport.calls.clear();
    transport.bodies.clear();
    await manage.markUnread(row);
    await manage.hide('c1');
    await manage.report('c1', ChatReportReason.spam, note: ' Ads ');
    await manage.report('c1', ChatReportReason.other);
    await manage.block('tunde');
    await manage.unblock('tunde');
    await manage.delete('c1');
    await manage.addMembers('c1', ['u2']);
    await manage.removeMember('c1', 'u2');
    expect(transport.calls, [
      'post /chat/mark-unread/c1/',
      'put /chat/update-conversation-state/c1/',
      'post /chat/report/c1/',
      'post /chat/report/c1/',
      'post /chat/block-user/ws/',
      'delete /chat/unblock-user/ws/tunde/',
      'delete /chat/delete-conversation/c1/',
      'post /chat/add-conversation-member/c1/',
      'delete /chat/remove-conversation-member/c1/u2/',
    ]);
    expect(transport.bodies, [
      {'message_id': 'm9'},
      {'is_hidden': true},
      {'reason': 'spam', 'message_id': null, 'note': 'Ads'},
      {'reason': 'other', 'message_id': null, 'note': null},
      {'user_id': 'tunde'},
      null,
      null,
      {
        'user_ids': ['u2'],
      },
      null,
    ]);
  });

  test('blocked people, message search and outside chats', () async {
    final blocked = await manage.blocked();
    expect(blocked.single.name, 'Tunde Bakare');
    expect(blocked.single.title, 'Sales lead');

    final hits = await manage.search(' rollout ');
    expect(transport.queries.last, {'q': 'rollout', 'page_size': 20});
    expect(hits.single.conversationId, 'c1');
    expect(hits.single.place, 'Tunde Bakare');
    expect(hits.single.body, 'The rollout is Friday');
    expect(hits.single.sender, 'Tunde Bakare');

    final outside = await manage.external();
    expect(outside.single.id, 'c1');
    expect(outside.single.blockedByMe, isTrue);
    expect(transport.calls, [
      'get /chat/list-blocked/ws/',
      'get /chat/search-messages/ws/',
      'get /chat/list-external-conversations/',
    ]);
  });
}

class _Transport implements NetworkCallsRepository {
  final calls = <String>[];
  final bodies = <Object?>[];
  final queries = <Map<String, dynamic>?>[];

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
  }) async {
    queries.add(queryParameters);
    return _ok('get', path, data, switch (path) {
      '/chat/get-conversation/c1/' => {
        ..._dm(),
        'can_manage': true,
        'members': [
          {'user': _tunde},
          {
            'user': {'id': 'me', 'first_name': 'Dana'},
          },
        ],
      },
      '/chat/list-blocked/ws/' => [
        {..._tunde, 'job_title': 'Sales lead'},
      ],
      '/chat/search-messages/ws/' => {
        'items': [
          {
            'message': {
              'id': 'm3',
              'body': 'The rollout is Friday',
              'sender': _tunde,
              'created_at': '2026-11-30T08:00:00Z',
            },
            'conversation': _dm(),
          },
        ],
      },
      '/chat/list-external-conversations/' => {
        'items': [_dm(blocked: true)],
      },
      _ => fail('Unexpected read $path'),
    });
  }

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
  }) async => _ok('post', path, data, <String, dynamic>{});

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
  Future<ApiResponse<T>> put<T>(
    String path, {
    Object? data,
    Map<String, dynamic>? queryParameters,
    bool withToken = true,
    CancelToken? cancelToken,
    bool logResponse = false,
    void Function(int, int)? onSendProgress,
    void Function(int, int)? onReceiveProgress,
  }) async => _ok('put', path, data, <String, dynamic>{});

  @override
  Future<ApiResponse<T>> delete<T>(
    String path, {
    Object? data,
    Map<String, dynamic>? queryParameters,
    bool withToken = true,
    CancelToken? cancelToken,
    bool logResponse = false,
  }) async => _ok('delete', path, data, <String, dynamic>{});
}
