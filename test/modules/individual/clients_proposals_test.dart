import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sabi_pipu_tms/core/config/environment.dart';
import 'package:sabi_pipu_tms/core/network/api_response.dart';
import 'package:sabi_pipu_tms/core/network/network_calls_repository.dart';
import 'package:sabi_pipu_tms/modules/authentication/domain/account.dart';
import 'package:sabi_pipu_tms/modules/home/application/live_home.dart';
import 'package:sabi_pipu_tms/modules/individual/application/clients_controller.dart';
import 'package:sabi_pipu_tms/modules/individual/application/individual_space.dart';
import 'package:sabi_pipu_tms/modules/individual/application/proposal_document_controller.dart';
import 'package:sabi_pipu_tms/modules/individual/data/proposal_documents_repository.dart';
import 'package:sabi_pipu_tms/modules/individual/domain/proposal_document.dart';
import 'package:sabi_pipu_tms/modules/workspace/domain/local_workspace.dart';
import 'package:sabi_pipu_tms/modules/workspace/domain/workspace_kind.dart';

const draft = WorkspaceRecord(
  id: '',
  section: WorkspaceSection.proposals,
  title: 'Scope of work',
  person: 'Acme',
);

void main() {
  late _Transport transport;
  late ProviderContainer container;
  final space = individualSpaceProvider('ws');
  final clients = clientsControllerProvider(('ws', false));

  setUp(() async {
    transport = _Transport();
    container = ProviderContainer.test(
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
    container.listen(space, (_, _) {});
    container.listen(clients, (_, _) {});
    await container.read(space.future);
  });

  List<WorkspaceRecord> records(WorkspaceSection section) =>
      container.read(space).requireValue.items(section).toList();

  test('client stages use people statuses and returned space', () async {
    final actions = container.read(clients.notifier);
    final client = records(WorkspaceSection.clients).single;
    expect((client.stage, client.notes), ('invited', 'Brand design'));
    expect(await actions.setStage(client, 'lead'), ClientChange.saved);
    expect(requestParts(transport.posts.single), [
      '/home/space-action/ws/',
      {
        'action': 'status',
        'module': 'clients',
        'item': 'client-1',
        'status': 'maybe',
      },
    ]);
    expect(records(WorkspaceSection.clients).single.stage, 'lead');
    expect(transport.gets.where((p) => p.contains('get-space')), hasLength(1));
  });

  test('live client creation sends documented fields', () async {
    final result = await container
        .read(clients.notifier)
        .save(
          const WorkspaceRecord(
            id: '',
            section: WorkspaceSection.clients,
            title: 'Studio partner',
            status: WorkspaceStatus.confirmed,
            fields: {'role': 'Design'},
          ),
          const [],
        );
    expect(result, ClientChange.saved);
    expect(requestParts(transport.posts.single), [
      '/home/space-action/ws/',
      {
        'action': 'add',
        'module': 'clients',
        'fields': {
          'title': 'Studio partner',
          'role': 'Design',
          'status': 'yes',
        },
      },
    ]);
  });

  test(
    'failed client status keeps the snapshot and proposal approval is refused',
    () async {
      final actions = container.read(clients.notifier);
      final client = records(WorkspaceSection.clients).single;
      transport.failPost = true;
      expect(await actions.setStage(client, 'past'), ClientChange.failed);
      expect(records(WorkspaceSection.clients).single.stage, 'invited');
      final proposal = records(WorkspaceSection.proposals).single;
      expect(
        await actions.setStage(proposal, 'sent'),
        ClientChange.unavailable,
      );
      expect(transport.posts, hasLength(1));
      expect(transport.gets.where((p) => p.contains('get-proposal')), isEmpty);
    },
  );

  test(
    'proposal opens lazily and preserves its layout and file IDs on save',
    () async {
      final record = records(WorkspaceSection.proposals).single;
      final provider = proposalDocumentControllerProvider(('ws', record));
      container.listen(provider, (_, _) {});
      final opened = await container.read(provider.future);
      expect(proposalText(opened.document.html), (
        text: '## Scope',
        editable: true,
      ));
      expect(transport.gets.last, '/home/get-proposal/ws/proposal-1/');
      final editor = container.read(provider.notifier);
      editor.editHtml(proposalHtml('## Scope\n**Terms** & <tax>'));
      await editor.save(record);
      expect(requestParts(transport.puts.single), [
        '/home/save-proposal/ws/proposal-1/',
        {
          'html':
              '<h2>Scope</h2><p><strong>Terms</strong> &amp; &lt;tax&gt;</p>',
          'layout': _layout,
          'file_ids': ['file-1'],
        },
      ]);
      expect(container.read(provider).requireValue.document.layout, _layout);
    },
  );

  test(
    'retrying a failed document save reuses the created space item',
    () async {
      final provider = proposalDocumentControllerProvider(('ws', null));
      container.listen(provider, (_, _) {});
      await container.read(provider.future);
      final editor = container.read(provider.notifier);
      editor.editHtml(proposalHtml('First draft'));
      transport.failPut = true;
      await expectLater(editor.save(draft), throwsA(isA<AccountFailure>()));
      expect(container.read(provider).requireValue.record?.id, 'proposal-2');
      transport.failPut = false;
      await editor.save(draft);
      expect(requestParts(transport.posts.single), [
        '/home/space-action/ws/',
        {
          'action': 'add',
          'module': 'proposals',
          'fields': {'title': draft.title, 'client': 'Acme'},
        },
      ]);
      expect(transport.puts.map((request) => request.$1), [
        '/home/save-proposal/ws/proposal-2/',
        '/home/save-proposal/ws/proposal-2/',
      ]);
    },
  );

  test(
    'malformed proposal reads normalize to a typed network failure',
    () async {
      transport.document = {'html': 123, 'layout': {}};
      final repository = container.read(proposalDocumentsRepositoryProvider);
      await expectLater(
        repository.open('ws', records(WorkspaceSection.proposals).single),
        throwsA(
          isA<AccountFailure>().having(
            (error) => error.type,
            'type',
            NetworkFailureType.invalidResponse,
          ),
        ),
      );
      expect(proposalText('<p>Scope<img src="attached.png"></p>'), (
        text: 'Scope',
        editable: false,
      ));
    },
  );

  test(
    'mock proposal documents use the local record without a transport',
    () async {
      final mock = ProviderContainer.test(
        overrides: [
          environmentProvider.overrideWithValue(
            const AppEnvironment(source: DataSource.mock),
          ),
          networkCallsRepositoryProvider.overrideWith(
            (_) => fail('Mock network call'),
          ),
        ],
      );
      final doc = await mock
          .read(proposalDocumentsRepositoryProvider)
          .open('ws', draft.copyWith(fields: {'documentBody': '## Scope'}));
      expect(doc.html, '<h2>Scope</h2>');
    },
  );
}

List<Object?> requestParts((String, Object?) request) => [
  request.$1,
  request.$2,
];

const _layout = {'size': 'a4', 'orientation': 'landscape', 'margins': 'normal'};

class _Transport implements NetworkCallsRepository {
  final gets = <String>[];
  final posts = <(String, Object?)>[];
  final puts = <(String, Object?)>[];
  var status = 'invited';
  var created = false, failPut = false, failPost = false;
  Map<String, Object?> document = {
    'html': '<h2>Scope</h2>',
    'layout': _layout,
    'file_ids': ['file-1'],
  };

  Map<String, Object?> get space => {
    'modules': [
      {
        'key': 'clients',
        'items': [
          {
            'id': 'client-1',
            'name': 'Acme',
            'status': status,
            'role': 'Brand design',
          },
        ],
      },
      {
        'key': 'proposals',
        'items': [
          {'id': 'proposal-1', 'title': 'Brand refresh', 'status': 'open'},
          if (created)
            {'id': 'proposal-2', 'title': draft.title, 'status': 'open'},
        ],
      },
    ],
  };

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
    gets.add(path);
    final body = switch (path) {
      '/home/get-space/ws/' => space,
      '/home/get-proposal/ws/proposal-1/' => document,
      '/task/list-tasks/ws/' => {'items': []},
      _ => fail('Unexpected GET $path'),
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
    posts.add((path, data));
    if (failPost) {
      return ApiResponse<T>.error(
        'offline',
        failureType: NetworkFailureType.connection,
      );
    }
    final body = data as Map;
    if (body['action'] == 'status') status = body['status'] as String;
    if (body['action'] == 'add' && body['module'] == 'proposals') {
      created = true;
    }
    return ApiResponse<T>.success(space as T);
  }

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
  }) async {
    puts.add((path, data));
    if (failPut) {
      return ApiResponse<T>.error(
        'offline',
        failureType: NetworkFailureType.connection,
      );
    }
    return ApiResponse<T>.success(data as T);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
