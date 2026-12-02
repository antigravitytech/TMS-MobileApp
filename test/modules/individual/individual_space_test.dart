import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sabi_pipu_tms/core/config/environment.dart';
import 'package:sabi_pipu_tms/core/network/api_response.dart';
import 'package:sabi_pipu_tms/core/network/network_calls_repository.dart';
import 'package:sabi_pipu_tms/modules/authentication/domain/account.dart';
import 'package:sabi_pipu_tms/modules/home/application/live_home.dart';
import 'package:sabi_pipu_tms/modules/individual/application/individual_space.dart';
import 'package:sabi_pipu_tms/modules/individual/data/individual_space_repository.dart';
import 'package:sabi_pipu_tms/modules/workspace/application/local_workspaces.dart';
import 'package:sabi_pipu_tms/modules/workspace/domain/local_workspace.dart';
import 'package:sabi_pipu_tms/modules/workspace/domain/workspace_kind.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('mock space reads and writes the on-device store', () async {
    SharedPreferences.setMockInitialValues({});
    final c = ProviderContainer.test(
      overrides: [
        networkCallsRepositoryProvider.overrideWith(
          (_) => fail('Mock contacted network'),
        ),
      ],
    );
    final store = c.read(localWorkspacesProvider.notifier);
    await c.read(localWorkspacesProvider.future);
    await store.create(WorkspaceKind.individual, 'Studio');
    final id = c
        .read(localWorkspacesProvider)
        .requireValue
        .workspaces
        .firstWhere((w) => w.kind == WorkspaceKind.individual)
        .id;
    expect(
      c.read(individualSpaceRepositoryProvider),
      isA<MockIndividualSpaceRepository>(),
    );
    final sub = c.listen(individualSpaceProvider(id), (_, _) {});
    addTearDown(sub.close);
    await c.read(individualSpaceProvider(id).future);
    final space = c.read(individualSpaceProvider(id).notifier);
    final before = space.section(WorkspaceSection.invoices).length;
    await space.add(
      const WorkspaceRecord(
        id: '',
        section: WorkspaceSection.invoices,
        title: 'Logo',
        amount: 50000,
      ),
    );
    final logo = space
        .section(WorkspaceSection.invoices)
        .firstWhere((r) => r.title == 'Logo');
    expect(space.section(WorkspaceSection.invoices).length, before + 1);
    await space.pay(logo, 20000);
    await space.setStatus(logo, WorkspaceStatus.done);
    final saved = space
        .section(WorkspaceSection.invoices)
        .firstWhere((r) => r.id == logo.id);
    expect((saved.paid, saved.status), (20000, WorkspaceStatus.done));
    await space.remove(saved);
    expect(space.section(WorkspaceSection.invoices).length, before);
  });

  test('records map to space-action fields', () {
    expect(spaceAmount(123456), '1234.56');
    expect(spaceAmount(5), '0.05');
    expect(spaceStatus(WorkspaceStatus.inProgress), 'doing');
    expect(spaceStatus(WorkspaceStatus.todo), 'open');
    expect(
      spaceFields(
        WorkspaceRecord(
          id: '',
          section: WorkspaceSection.time,
          title: 'Design review',
          person: 'Acme',
          date: DateTime(2026, 11, 20),
          duration: 90,
          flagged: true,
        ),
      ),
      {
        'title': 'Design review',
        'client': 'Acme',
        'date': '2026-11-20',
        'hours': 1.5,
        'billable': true,
      },
    );
    expect(
      spaceFields(
        const WorkspaceRecord(
          id: '',
          section: WorkspaceSection.clients,
          title: 'Bola',
          person: 'Ops',
        ),
      ),
      {'title': 'Bola', 'owner': 'Ops', 'status': 'open'},
    );
  });

  group('live space', () {
    late _Transport transport;
    late ProviderContainer c;

    setUp(() {
      transport = _Transport();
      c = ProviderContainer.test(
        overrides: [
          environmentProvider.overrideWithValue(
            const AppEnvironment(source: DataSource.live),
          ),
          networkCallsRepositoryProvider.overrideWithValue(transport),
          activeLiveWorkspaceProvider.overrideWithValue(
            AccountWorkspace.fromJson({
              'id': 'ws',
              'name': 'Studio',
              'kind': 'individual',
              'approval_status': 'approved',
            }),
          ),
        ],
      );
    });

    test('loads the space with tasks in parallel', () async {
      final space = await c.read(individualSpaceRepositoryProvider).load('ws');
      expect(transport.reads, {'/home/get-space/ws/', '/task/list-tasks/ws/'});
      expect(space.kind, WorkspaceKind.individual);
      expect(space.items(WorkspaceSection.invoices).single.amount, 50000);
      expect(space.items(WorkspaceSection.gigs), isEmpty);
      expect(space.items(WorkspaceSection.tasks).single.title, 'Send files');
    });

    test('an action replaces the space and keeps tasks', () async {
      final repo = c.read(individualSpaceRepositoryProvider);
      final loaded = await repo.load('ws');
      final invoice = loaded.items(WorkspaceSection.invoices).single;
      final paid = await repo.pay('ws', invoice, 20000);
      expect(transport.write?.$1, '/home/space-action/ws/');
      expect(transport.write?.$2, {
        'action': 'pay',
        'item': 'i1',
        'amount': '200.00',
        'module': 'invoices',
      });
      expect(paid.items(WorkspaceSection.invoices).single.paid, 20000);
      expect(paid.items(WorkspaceSection.tasks), hasLength(1));
    });

    test('gigs are not space modules', () async {
      await expectLater(
        c
            .read(individualSpaceRepositoryProvider)
            .add(
              'ws',
              const WorkspaceRecord(
                id: '',
                section: WorkspaceSection.gigs,
                title: 'New gig',
              ),
            ),
        throwsA(isA<UnsupportedSpaceSection>()),
      );
      expect(transport.write, isNull);
    });

    test('tasks failing alone still shows the space', () async {
      transport.failing = '/task/list-tasks/ws/';
      final space = await c.read(individualSpaceRepositoryProvider).load('ws');
      expect(space.items(WorkspaceSection.invoices), hasLength(1));
      expect(space.items(WorkspaceSection.tasks), isEmpty);
    });

    test('a failed space load is a typed failure', () async {
      transport.failing = '/home/get-space/ws/';
      await expectLater(
        c.read(individualSpaceRepositoryProvider).load('ws'),
        throwsA(isA<AccountFailure>()),
      );
    });

    test('another workspace id is refused', () async {
      await expectLater(
        c.read(individualSpaceRepositoryProvider).load('other'),
        throwsA(isA<AccountFailure>()),
      );
      expect(transport.reads, isEmpty);
    });
  });
}

Map<String, dynamic> _space({String paid = '0'}) => {
  'kind': 'individual',
  'modules': [
    {
      'type': 'money',
      'key': 'invoices',
      'items': [
        {
          'id': 'i1',
          'title': 'Logo pack',
          'client': 'Acme',
          'amount': '500.00',
          'paid': paid,
          'status': 'open',
        },
      ],
    },
  ],
};

class _Transport implements NetworkCallsRepository {
  final reads = <String>{};
  (String, Object?)? write;
  String? failing;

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
    if (path == failing) {
      return ApiResponse<T>.error(
        'boom',
        failureType: NetworkFailureType.server,
      );
    }
    final Object body = switch (path) {
      '/home/get-space/ws/' => _space(),
      _ => {
        'items': [
          {'id': 't1', 'title': 'Send files', 'status': 'todo'},
        ],
      },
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
    write = (path, data);
    return ApiResponse<T>.success(_space(paid: '200.00') as T);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
