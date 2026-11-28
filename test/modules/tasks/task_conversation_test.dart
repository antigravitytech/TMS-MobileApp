import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sabi_pipu_tms/core/network/api_response.dart';
import 'package:sabi_pipu_tms/core/network/network_calls_repository.dart';
import 'package:sabi_pipu_tms/modules/authentication/domain/account.dart';
import 'package:sabi_pipu_tms/modules/chat/data/chat_repository.dart';

void main() {
  test('a task opens its own conversation, named after the task', () async {
    final transport = _Transport();
    final chat = LiveChatRepository(
      transport,
      workspace: AccountWorkspace.fromJson({
        'id': 'ws',
        'name': 'Studio',
        'kind': 'individual',
        'approval_status': 'approved',
      }),
      me: 'me',
    );
    final row = await chat.startTask('t 1');
    expect(transport.posted, '/chat/start-task-conversation/t%201/');
    expect(row.id, 'c9');
    expect(row.name, 'TK-142 · Fix webhook');
  });
}

class _Transport implements NetworkCallsRepository {
  String? posted;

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
  }) async {
    posted = path;
    return ApiResponse<T>.success(
      <String, dynamic>{
            'id': 'c9',
            'kind': 'task',
            'title': 'Fix webhook',
            'task': {'id': 't 1', 'reference': 'TK-142'},
            'updated_at': '2026-11-27T09:00:00Z',
          }
          as T,
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
