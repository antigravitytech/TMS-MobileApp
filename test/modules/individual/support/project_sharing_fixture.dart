import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sabi_pipu_tms/core/config/environment.dart';
import 'package:sabi_pipu_tms/core/network/api_response.dart';
import 'package:sabi_pipu_tms/core/network/network_calls_repository.dart';
import 'package:sabi_pipu_tms/modules/authentication/application/account_session.dart';
import 'package:sabi_pipu_tms/modules/authentication/domain/account.dart';
import 'package:sabi_pipu_tms/modules/home/application/live_home.dart';
import 'package:sabi_pipu_tms/modules/individual/domain/project_sharing.dart';

const sharingKey = (
  workspaceId: 'solo',
  projectId: 'project-1',
  type: ShareTarget.project,
);
const sharingUser = 'user-client';

ProviderContainer sharingContainer(SharingTransport transport) {
  final container = ProviderContainer.test(
    overrides: [
      environmentProvider.overrideWithValue(
        const AppEnvironment(source: DataSource.live),
      ),
      networkCallsRepositoryProvider.overrideWithValue(transport),
      activeLiveWorkspaceProvider.overrideWithValue(
        AccountWorkspace.fromJson({
          'id': 'solo',
          'kind': 'individual',
          'name': 'Studio',
          'approval_status': 'approved',
        }),
      ),
    ],
  );
  container
      .read(accountSessionProvider.notifier)
      .update(
        const Account(
          id: 'me',
          email: 'me@example.test',
          firstName: 'Sam',
          lastName: 'Ade',
          verified: true,
        ),
      );
  return container;
}

class SharingTransport implements NetworkCallsRepository {
  final reads = <(String, Map<String, dynamic>?)>[];
  final writes = <(String, Object?)>[];
  final entries = <Map<String, Object?>>[
    {
      'id': 'entry-1',
      'email': 'client@example.test',
      'user': _client,
      'status': 'active',
      'role': 'client',
      'level': 'view',
      'client_can': ['progress'],
    },
  ];
  String role = 'member', owner = 'me', linkLevel = 'none';
  NetworkFailureType? writeFailure, roleFailure;
  bool malformedAccess = false;

  static const _client = {
    'id': sharingUser,
    'first_name': 'Ada',
    'last_name': 'Client',
  };

  Map<String, Object?> access({bool task = false}) => {
    'resource_type': task ? 'task' : 'project',
    'resource_id': malformedAccess
        ? 'other-project'
        : task
        ? 'task-1'
        : 'project-1',
    'resource_name': task ? 'Logo draft' : 'Website',
    'owner': {'id': owner},
    'link_level': linkLevel,
    'people': entries,
  };

  List<Map<String, Object?>> collaborators() => [
    for (final entry in entries)
      {
        ...entry,
        'access': [
          {
            'entry_id': entry['id'],
            'resource_type': 'project',
            'resource_id': 'project-1',
            'resource_name': 'Website',
            'level': entry['level'],
          },
        ],
      },
    {
      'role': 'member',
      'status': 'active',
      'email': 'member@example.test',
      'access': [],
    },
  ];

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
    expect(withToken, isTrue);
    reads.add((path, queryParameters));
    if (path == '/people/my-context/solo/' && roleFailure != null) {
      return ApiResponse.error('Role unavailable', failureType: roleFailure!);
    }
    final Object payload = switch (path) {
      '/share/list-collaborators/solo/' => collaborators(),
      '/share/get-access/project/project-1/' => access(),
      '/people/my-context/solo/' => {'role': role},
      '/project/list-projects/solo/' => {
        'total_pages': 2,
        'items': queryParameters?['page'] == 1
            ? [
                {'id': 'project-1', 'name': 'Website'},
              ]
            : [
                {'id': 'project-2', 'name': 'Brand'},
              ],
      },
      '/home/get-space/solo/' => {
        'modules': [
          {
            'key': 'clients',
            'items': [
              {
                'id': 'row-1',
                'name': 'Studio contact',
                'member_id': sharingUser,
                'status': 'yes',
              },
              {'id': 'row-2', 'name': 'Ada Client', 'status': 'maybe'},
            ],
          },
        ],
      },
      '/task/list-tasks/solo/' || '/chat/list-messages/dm-1/' => {'items': []},
      _ => fail('Unexpected GET $path'),
    };
    return ApiResponse<T>.success(payload as T);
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
  }) async {
    expect(withToken, isTrue);
    writes.add((path, data));
    if (writeFailure case final failure?) {
      return ApiResponse.error('Unavailable', failureType: failure);
    }
    if (path == '/chat/start-dm/solo/') {
      return ApiResponse<T>.success(
        {
              'id': 'dm-1',
              'kind': 'dm',
              'peer': _client,
              'is_external': true,
              'request_status': 'none',
            }
            as T,
      );
    }
    final task = path == '/share/update-access/task/task-1/';
    if (!task) expect(path, '/share/update-access/project/project-1/');
    final change = data as Map<String, Object?>;
    final entry = entries
        .where((p) => p['id'] == change['entry_id'])
        .firstOrNull;
    switch (change['action']) {
      case 'invite':
        entries.add({
          'id': 'entry-${entries.length + 1}',
          'email': (change['emails'] as List).first,
          'user': null,
          'status': 'pending',
          'role': change['role'],
          'level': change['level'],
          'client_can': change['client_can'],
        });
      case 'set_link':
        linkLevel = change['level'] as String;
      case 'set_level':
        entry!['level'] = change['level'];
      case 'set_client':
        entry!['client_can'] = change['client_can'];
      case 'remove':
        entries.remove(entry);
      case 'resend':
        expect(entry?['status'], 'pending');
      default:
        fail('Unexpected sharing action');
    }
    return ApiResponse<T>.success(access(task: task) as T);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
