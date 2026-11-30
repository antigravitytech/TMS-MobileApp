import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sabi_pipu_tms/core/network/api_response.dart';
import 'package:sabi_pipu_tms/core/network/network_calls_repository.dart';
import 'package:sabi_pipu_tms/modules/authentication/domain/account.dart';
import 'package:sabi_pipu_tms/modules/chat/data/chat_repository.dart';
import 'package:sabi_pipu_tms/modules/chat/domain/chat_models.dart';

void main() {
  late _Transport transport;
  late LiveChatRepository chat;
  final message = ChatMessage(
    id: 'm 1',
    body: 'Morning',
    sender: 'Tunde Bakare',
    mine: false,
    at: DateTime(2026, 11, 30, 9),
  );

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

  test('reactions toggle by emoji and parse every count', () async {
    final m = await chat.react(message, '🔥');
    expect(transport.calls, ['post /chat/toggle-reaction/m%201/']);
    expect(transport.bodies, [
      {'emoji': '🔥'},
    ]);
    expect(m.reactions, [
      (emoji: '❤️', count: 2, mine: false),
      (emoji: '🔥', count: 1, mine: true),
    ]);
    expect(m.hearts, 2);
    expect(m.pinned, isTrue);
    expect(m.edited, isTrue);
  });

  test('pin, edit and delete use their own verbs', () async {
    await chat.pin(message, pinned: true);
    await chat.edit(message, 'Good morning');
    await chat.delete(message);
    expect(transport.calls, [
      'patch /chat/pin-message/m%201/',
      'patch /chat/edit-message/m%201/',
      'delete /chat/delete-message/m%201/',
    ]);
    expect(transport.bodies, [
      {'pinned': true},
      {'body': 'Good morning'},
      null,
    ]);
  });

  test('details list pins and files, and set notifications', () async {
    final pinned = await chat.pinnedMessages('c1');
    expect(pinned.single.body, 'Morning');
    final files = await chat.files('c1');
    expect(files.single.$1.name, 'brief.pdf');
    expect(files.single.$2, 'Tunde Bakare');
    await chat.setNotify('c1', ChatNotify.mentions);
    await chat.setNotify('c1', ChatNotify.muted);
    expect(transport.calls.skip(2), [
      'put /chat/update-conversation-state/c1/',
      'put /chat/update-conversation-state/c1/',
    ]);
    expect(transport.bodies.skip(2), [
      {'is_muted': false, 'mentions_only': true},
      {'is_muted': true, 'mentions_only': false},
    ]);
  });
}

final _tunde = {
  'id': 'tunde',
  'email': 'tunde@example.test',
  'first_name': 'Tunde',
  'last_name': 'Bakare',
};

Map<String, dynamic> get _messageJson => {
  'id': 'm 1',
  'type': 'text',
  'body': 'Morning',
  'sender': _tunde,
  'created_at': '2026-11-30T08:00:00Z',
  'is_pinned': true,
  'edited_at': '2026-11-30T08:05:00Z',
  'reactions': [
    {'emoji': '❤️', 'count': 2, 'reacted_by_me': false},
    {'emoji': '🔥', 'count': 1, 'reacted_by_me': true},
  ],
};

class _Transport implements NetworkCallsRepository {
  /// `verb path` for each request, and the bodies in the same order.
  /// Records holding maps compare by identity, so the two are kept apart.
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
  }) async {
    expect(queryParameters, {'page_size': 50});
    return _ok('get', path, data, switch (path) {
      '/chat/list-pinned-messages/c1/' => {
        'items': [_messageJson],
      },
      '/chat/list-conversation-files/c1/' => {
        'items': [
          {
            'file_name': 'brief.pdf',
            'kind': 'document',
            'file_url': 'https://files.example.test/brief.pdf',
            'file_size': 2048,
            'sender': _tunde,
          },
        ],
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
  }) async => _ok('post', path, data, _messageJson);

  @override
  Future<ApiResponse<T>> patch<T>(
    String path, {
    Object? data,
    Map<String, dynamic>? queryParameters,
    bool withToken = true,
    CancelToken? cancelToken,
    bool logResponse = false,
  }) async => _ok('patch', path, data, _messageJson);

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
