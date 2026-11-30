import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sabi_pipu_tms/core/network/api_response.dart';
import 'package:sabi_pipu_tms/core/network/network_calls_repository.dart';
import 'package:sabi_pipu_tms/modules/admin/application/admin_controller.dart';
import 'package:sabi_pipu_tms/modules/admin/data/live_admin_repository.dart';
import 'package:sabi_pipu_tms/modules/admin/data/mock_admin_repository.dart';
import 'package:sabi_pipu_tms/modules/authentication/domain/account.dart';

void main() {
  test('renames the workspace and uploads its logo', () async {
    final transport = _Transport();
    final repository = LiveAdminRepository(
      transport,
      workspace: AccountWorkspace.fromJson({
        'id': 'ws',
        'name': 'Acme',
        'kind': 'business',
        'approval_status': 'approved',
      }),
    );
    final renamed = await repository.rename('Acme HQ');
    expect(transport.writes.first.$2, '/workspace/update-workspace/ws/');
    expect(transport.writes.first.$3, {'name': 'Acme HQ'});
    expect(renamed.name, 'Acme HQ');
    expect(renamed.logo, 'https://files.example.test/logo.png');

    final file = File('${Directory.systemTemp.path}/logo-test.png')
      ..writeAsBytesSync([137, 80, 78, 71]);
    addTearDown(file.deleteSync);
    await repository.setLogo(file.path, 'logo.png');
    final (method, path, body) = transport.writes.last;
    expect((method, path), ('POST', '/workspace/set-logo/ws/'));
    expect((body! as FormData).files.single.value.filename, 'logo.png');
  });

  test('mock rename and logo stay for the session', () async {
    final repository = MockAdminRepository(MockAdminStore(), me: 'Chioma');
    await repository.rename('Acme HQ');
    final s = await repository.setLogo('/tmp/logo.png', 'logo.png');
    expect((s.name, s.logo), ('Acme HQ', '/tmp/logo.png'));
  });

  test('logo types and workspace names are checked first', () {
    expect(logoError('brand.PNG'), isNull);
    expect(logoError('brand.svg'), 'admin.settings.logo_type');
    expect(workspaceNameError('  '), 'admin.settings.need_name');
    expect(workspaceNameError('x' * 101), 'admin.settings.long_name');
    expect(workspaceNameError('Acme'), isNull);
  });
}

class _Transport implements NetworkCallsRepository {
  final writes = <(String, String, Object?)>[];

  Future<ApiResponse<T>> _write<T>(
    String method,
    String path,
    Object? data,
  ) async {
    writes.add((method, path, data));
    return ApiResponse<T>.success({'message': 'ok'} as T);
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
    expect(path, '/workspace/get-workspace/ws/');
    return ApiResponse<T>.success(
      {'name': 'Acme HQ', 'logo': 'https://files.example.test/logo.png'} as T,
    );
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
  }) => _write('POST', path, data);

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
  }) => _write('PUT', path, data);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
