import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sabi_pipu_tms/core/config/environment.dart';
import 'package:sabi_pipu_tms/core/network/api_response.dart';
import 'package:sabi_pipu_tms/core/network/authorized_download.dart';
import 'package:sabi_pipu_tms/core/network/network_calls_repository.dart';
import 'package:sabi_pipu_tms/modules/admin/application/admin_controller.dart';
import 'package:sabi_pipu_tms/modules/admin/domain/admin.dart';
import 'package:sabi_pipu_tms/modules/authentication/domain/account.dart';
import 'package:sabi_pipu_tms/modules/home/application/live_home.dart';

class _Download implements AuthorizedDownload {
  final paths = <String>[];
  @override
  Future<ApiResponse<Uint8List>> get(
    String path, {
    Map<String, dynamic>? queryParameters,
  }) async {
    paths.add(path);
    return ApiResponse.success(Uint8List.fromList(utf8.encode('Name,Email\n')));
  }
}

class _Transport implements NetworkCallsRepository {
  final paths = <String>[];
  @override
  Future<ApiResponse<T>> get<T>(
    String path, {
    Object? data,
    Map<String, dynamic>? queryParameters,
    bool withToken = true,
    CancelToken? cancelToken,
    bool logResponse = false,
    void Function(int, int)? onReceiveProgress,
  }) async {
    paths.add(path);
    return ApiResponse<T>.success(
      <String, dynamic>{'invite_url': 'https://app.example.test/invite?t=1'}
          as T,
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  test('live People export and invite link', () async {
    final download = _Download();
    final transport = _Transport();
    final c = ProviderContainer.test(
      overrides: [
        environmentProvider.overrideWithValue(
          const AppEnvironment(source: DataSource.live),
        ),
        authorizedDownloadProvider.overrideWithValue(download),
        networkCallsRepositoryProvider.overrideWithValue(transport),
        activeLiveWorkspaceProvider.overrideWithValue(
          AccountWorkspace.fromJson({
            'id': 'ws',
            'name': 'Acme',
            'kind': 'business',
            'approval_status': 'approved',
          }),
        ),
      ],
    );
    final csv = await c.read(exportPeopleProvider)!();
    expect(utf8.decode(csv), startsWith('Name,Email'));
    expect(download.paths, ['/people/export-people/ws/']);

    final link = await c.read(inviteLinkProvider)!(
      const WorkspaceMember(
        id: 'inv 1',
        name: 'Ada',
        email: 'ada@example.test',
        role: MemberRole.member,
        status: MemberStatus.invited,
      ),
    );
    expect(link, 'https://app.example.test/invite?t=1');
    expect(transport.paths, ['/workspace/get-invite-link/ws/inv%201/']);
  });

  test('the preview offers neither', () {
    final c = ProviderContainer.test();
    expect(c.read(exportPeopleProvider), isNull);
    expect(c.read(inviteLinkProvider), isNull);
  });
}
