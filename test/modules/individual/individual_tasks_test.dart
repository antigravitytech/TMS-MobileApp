import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sabi_pipu_tms/core/config/environment.dart';
import 'package:sabi_pipu_tms/core/network/api_response.dart';
import 'package:sabi_pipu_tms/core/network/network_calls_repository.dart';
import 'package:sabi_pipu_tms/modules/authentication/application/account_session.dart';
import 'package:sabi_pipu_tms/modules/authentication/domain/account.dart';
import 'package:sabi_pipu_tms/modules/home/application/live_home.dart';
import 'package:sabi_pipu_tms/modules/home/data/live_space_projection.dart';
import 'package:sabi_pipu_tms/modules/individual/application/individual_home.dart';
import 'package:sabi_pipu_tms/modules/tasks/domain/task.dart';
import 'package:sabi_pipu_tms/modules/workspace/domain/workspace_kind.dart';

void main() {
  late _Transport transport;
  late ProviderContainer container;
  final quickAdd = individualHomeProvider('solo');

  setUp(() {
    transport = _Transport();
    container = ProviderContainer.test(
      overrides: [
        environmentProvider.overrideWithValue(
          const AppEnvironment(source: DataSource.live),
        ),
        networkCallsRepositoryProvider.overrideWithValue(transport),
        activeLiveWorkspaceProvider.overrideWithValue(
          AccountWorkspace.fromJson({
            'id': 'solo',
            'name': 'Studio',
            'kind': 'individual',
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
            firstName: 'Ari',
            lastName: 'Lee',
            verified: true,
          ),
        );
    container.listen(quickAdd, (_, _) {});
  });

  test(
    'Individual Tasks is enabled and Home creates a self-assigned task directly',
    () async {
      expect(
        liveWorkspaceSections[WorkspaceKind.individual],
        contains(WorkspaceSection.tasks),
      );
      final actions = container.read(quickAdd.notifier)
        ..edit('Review budget today !high');
      final task = await actions.addLive();
      expect(task?.title, 'Review budget');
      expect(task?.scopes, contains(TaskScope.mine));
      expect(container.read(quickAdd), '');
      expect(transport.writes.single.$1, '/task/create-task/solo/');
      expect(transport.writes.single.$2, {
        'title': 'Review budget',
        'assignee_ids': ['me'],
        'priority': 'high',
        'type': 'standalone',
        'visibility': 'public',
        'due_date': DateTime.now().toIso8601String().split('T').first,
      });
      expect(transport.reads, isEmpty);
    },
  );

  test('Home resolves project and person tokens to workspace IDs', () async {
    final actions = container.read(quickAdd.notifier)
      ..edit('Send quote #brand-refresh @tunde');
    final task = await actions.addLive();
    expect(task?.scopes, contains(TaskScope.requests));
    expect(transport.writes.single.$2, containsPair('project_id', 'project-1'));
    expect(
      transport.writes.single.$2,
      containsPair('assignee_ids', ['user-1']),
    );
    expect(
      transport.reads,
      unorderedEquals([
        '/project/list-projects/solo/',
        '/workspace/list-members/solo/',
      ]),
    );
  });

  test(
    'a missing token keeps the task draft and sends no create request',
    () async {
      const line = 'Review budget #unknown';
      final actions = container.read(quickAdd.notifier)..edit(line);
      await expectLater(
        actions.addLive(),
        throwsA(isA<QuickTaskTargetUnavailable>()),
      );
      expect(container.read(quickAdd), line);
      expect(transport.writes, isEmpty);
    },
  );
}

class _Transport implements NetworkCallsRepository {
  final reads = <String>[];
  final writes = <(String, Object?)>[];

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
    reads.add(path);
    final body = switch (path) {
      '/project/list-projects/solo/' => {
        'items': [
          {'id': 'project-1', 'name': 'Brand Refresh'},
        ],
      },
      '/workspace/list-members/solo/' => {
        'items': [
          {
            'user': {
              'id': 'user-1',
              'first_name': 'Tunde',
              'last_name': 'Example',
            },
          },
        ],
      },
      _ => fail('Unexpected request $path'),
    };
    return ApiResponse<T>.success(body as T);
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
    expect(path, '/task/create-task/solo/');
    writes.add((path, data));
    final body = data as Map<String, dynamic>;
    return ApiResponse<T>.success(
      [
            {
              'id': 'task-1',
              'title': body['title'],
              'type': body['type'],
              'status': 'not_started',
              'priority': body['priority'],
              'due_date': body['due_date'],
            },
          ]
          as T,
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
