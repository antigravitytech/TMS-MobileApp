import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sabi_pipu_tms/core/config/environment.dart';
import 'package:sabi_pipu_tms/core/network/token_utils.dart';
import 'package:sabi_pipu_tms/modules/authentication/application/account_session.dart';
import 'package:sabi_pipu_tms/modules/authentication/data/auth_repository.dart';
import 'package:sabi_pipu_tms/modules/chores/application/chores_board.dart';
import 'package:sabi_pipu_tms/modules/family/data/kid_home_data.dart';
import 'package:sabi_pipu_tms/modules/home/application/live_home.dart';
import 'package:sabi_pipu_tms/modules/individual/application/individual_space.dart';
import 'package:sabi_pipu_tms/modules/tasks/application/tasks_controller.dart';
import 'package:sabi_pipu_tms/modules/tasks/domain/task.dart';
import 'package:sabi_pipu_tms/modules/workspace/domain/workspace_kind.dart';

void main() {
  test(
    'real Dio transports sign-in and dispatches authenticated APIs for all three workspace kinds',
    () async {
      FlutterSecureStorage.setMockInitialValues({});
      await TokenUtils().clearTokens();
      addTearDown(TokenUtils().clearTokens);
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(() => server.close(force: true));
      final seen = <(String, String, String?)>[];
      server.listen((request) async {
        final path = request.uri.path;
        final token = request.headers.value(HttpHeaders.authorizationHeader);
        seen.add((request.method, path, token));
        await request.drain<void>();
        request.response.headers.contentType = ContentType.json;
        request.response.write(jsonEncode(_response(path)));
        await request.response.close();
      });

      final container = ProviderContainer.test(
        overrides: [
          environmentProvider.overrideWithValue(
            AppEnvironment(
              source: DataSource.live,
              apiBaseUrl: 'http://127.0.0.1:${server.port}',
            ),
          ),
        ],
      );
      final auth = container.read(authRepositoryProvider);
      final account = await auth.signIn(
        'fixture@example.test',
        'fixture-password',
        true,
        Duration.zero,
      );
      container
          .read(accountSessionProvider.notifier)
          .update(account!, newSession: true);
      container.listen(accountWorkspacesProvider, (_, _) {});
      final accounts = await container.read(accountWorkspacesProvider.future);
      expect(accounts.map((workspace) => workspace.kind), [
        'business',
        'individual',
        'family',
      ]);

      final selection = container.read(liveWorkspaceSelectionProvider.notifier);
      for (final workspace in accounts) {
        selection.select(workspace);
        final home = liveHomeProvider(workspace);
        container.listen(home, (_, _) {});
        final dashboard = await container.read(home.future);
        expect(dashboard.data.failed, isEmpty);
        switch (workspace.kind) {
          case 'business':
            expect(dashboard.space, isNull);
            final tasks = tasksListProvider(TaskScope.mine);
            container.listen(tasks, (_, _) {});
            final list = await container.read(tasks.future);
            expect(list.tasks.single.title, 'Verify delivery');
          case 'individual':
            final space = individualSpaceProvider(workspace.id);
            container.listen(space, (_, _) {});
            final snapshot = await container.read(space.future);
            expect(
              snapshot.items(WorkspaceSection.clients).single.title,
              'Fixture client',
            );
          case 'family':
            final chores = choresBoardProvider(workspace.id);
            container.listen(chores, (_, _) {});
            final board = await container.read(chores.future);
            expect(familyHomeRole(dashboard.data), FamilyHomeRole.parent);
            expect(board.chores.single.title, 'Tidy room');
        }
      }

      for (final path in [
        '/task/list-tasks/business/',
        '/home/get-space/individual/',
        '/home/get-family/family/',
        '/school/list-items/family/',
      ]) {
        expect(seen, contains(('GET', path, 'Bearer fixture-token')));
      }
      expect(seen.first, ('POST', '/auth/login/', null));
      final previous = container.read(activeLiveWorkspaceProvider);
      var workspaceChanges = 0;
      container.listen(
        activeLiveWorkspaceProvider,
        (_, _) => workspaceChanges++,
      );
      await container
          .refresh(accountWorkspacesProvider.future)
          .then<void>((_) {});
      expect(container.read(activeLiveWorkspaceProvider), previous);
      expect(workspaceChanges, 0);
    },
  );
}

Object _response(String path) {
  final parts = Uri.parse(path).pathSegments;
  return switch (path) {
    '/auth/login/' => {
      'user': {
        'id': 'member',
        'email': 'fixture@example.test',
        'first_name': 'Ari',
        'is_verified': true,
      },
      'access_token': 'fixture-token',
      'token_type': 'bearer',
    },
    '/workspace/list-workspaces/' => {
      'items': [
        for (final kind in ['business', 'individual', 'family'])
          {
            'id': kind,
            'name': kind,
            'kind': kind,
            'approval_status': 'approved',
          },
      ],
      'total_pages': 1,
    },
    '/task/list-tasks/business/' => {
      'items': [
        {
          'id': 'task',
          'title': 'Verify delivery',
          'status': 'not_started',
          'priority': 'medium',
          'type': 'standalone',
        },
      ],
      'total_pages': 1,
    },
    '/home/get-space/individual/' => {
      'modules': [
        {
          'key': 'clients',
          'items': [
            {'id': 'client', 'title': 'Fixture client'},
          ],
        },
      ],
    },
    '/home/get-space/family/' => {
      'modules': [
        {
          'key': 'chores',
          'items': [
            {'id': 'chore', 'title': 'Tidy room'},
          ],
        },
      ],
    },
    '/home/get-family/family/' => {'points': [], 'rewards': []},
    '/school/list-items/family/' => [],
    _ when parts[0] == 'people' => {'role': 'owner'},
    _ => {'items': [], 'total_pages': 1},
  };
}
