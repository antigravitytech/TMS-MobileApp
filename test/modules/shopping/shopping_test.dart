import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sabi_pipu_tms/core/config/environment.dart';
import 'package:sabi_pipu_tms/core/network/api_response.dart';
import 'package:sabi_pipu_tms/core/network/network_calls_repository.dart';
import 'package:sabi_pipu_tms/modules/authentication/domain/account.dart';
import 'package:sabi_pipu_tms/modules/home/application/live_home.dart';
import 'package:sabi_pipu_tms/modules/shopping/application/shopping_controller.dart';
import 'package:sabi_pipu_tms/modules/shopping/application/shopping_list.dart';
import 'package:sabi_pipu_tms/modules/shopping/domain/shopping_item_details.dart';
import 'package:sabi_pipu_tms/modules/workspace/domain/workspace_kind.dart';

void main() {
  final provider = shoppingListProvider('family');
  final filters = shoppingControllerProvider('family');
  late _Transport transport;
  late ProviderContainer container;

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
            'id': 'family',
            'kind': 'family',
            'name': 'Family',
            'approval_status': 'approved',
          }),
        ),
      ],
    );
  });

  test(
    'loads stores from where and updates from each action response',
    () async {
      container.listen(provider, (_, _) {});
      container.listen(filters, (_, _) {});
      final first = (await container.read(provider.future)).single;
      expect(first.fields['store'], 'Shoprite');
      expect(first.status, WorkspaceStatus.todo);
      final actions = container.read(filters.notifier);
      actions.store('market');
      expect(await actions.add('Plantain'), isTrue);
      expect(transport.writes.first, {
        'action': 'add',
        'module': 'shopping',
        'fields': {'title': 'Plantain', 'where': 'Market'},
      });
      final added = container.read(provider).requireValue.last;
      expect((added.title, added.fields['store']), ('Plantain', 'Market'));
      await actions.toggleCart(added);
      final inCart = container.read(provider).requireValue.last;
      expect(inCart.status, WorkspaceStatus.inProgress);
      expect(await actions.toggleBought(inCart), isTrue);
      expect(transport.writes.last, {
        'action': 'status',
        'module': 'shopping',
        'item': '2',
        'status': 'done',
      });
      expect(
        container.read(provider).requireValue.last.status,
        WorkspaceStatus.done,
      );
      expect(transport.reads, ['/home/get-space/family/']);
    },
  );

  test(
    'malformed response returns an error and leaves retry to the screen',
    () async {
      transport.malformed = true;
      container.listen(provider, (_, _) {});
      await expectLater(
        container.read(provider.future),
        throwsA(
          isA<AccountFailure>().having(
            (error) => error.type,
            'type',
            NetworkFailureType.invalidResponse,
          ),
        ),
      );
      expect(transport.reads, hasLength(1));
      transport.malformed = false;
      final retry = await container.refresh(provider.future);
      expect(retry.single.title, 'Bread');
    },
  );

  test(
    'adds quantity and category, increments quantity and removes by ID',
    () async {
      container.listen(provider, (_, _) {});
      container.listen(filters, (_, _) {});
      await container.read(provider.future);
      final actions = container.read(filters.notifier);
      actions.store('anywhere');
      expect(
        await actions.add(
          '  Rice ',
          details: ShoppingItemDetails.fromInput(' 2 ', ' Dry goods '),
        ),
        isTrue,
      );
      final rice = container.read(provider).requireValue.last;
      expect(
        (rice.title, rice.shoppingQuantity, rice.group),
        ('Rice', 2, 'Dry goods'),
      );
      await actions.incrementQuantity(rice);
      final updated = container.read(provider).requireValue.last;
      expect(
        (updated.shoppingQuantity, updated.group, updated.status),
        (3, 'Dry goods', WorkspaceStatus.todo),
      );
      await actions.remove(updated);
      expect(container.read(provider).requireValue.single.title, 'Bread');
      expect(transport.writes, [
        {
          'action': 'add',
          'module': 'shopping',
          'fields': {'title': 'Rice', 'count': 2, 'group': 'Dry goods'},
        },
        {'action': 'count', 'module': 'shopping', 'item': '2'},
        {'action': 'remove', 'module': 'shopping', 'item': '2'},
      ]);
      expect(transport.reads, ['/home/get-space/family/']);
    },
  );

  test('invalid quantities and failed removal leave the list intact', () async {
    container.listen(provider, (_, _) {});
    container.listen(filters, (_, _) {});
    final first = (await container.read(provider.future)).single;
    final actions = container.read(filters.notifier);
    expect(
      () => ShoppingItemDetails.fromInput('1.5', ''),
      throwsA(ShoppingInputError.invalidQuantity),
    );
    await expectLater(
      actions.add('Bread', details: const ShoppingItemDetails(quantity: 0)),
      throwsA(ShoppingInputError.invalidQuantity),
    );
    expect(transport.writes, isEmpty);
    transport.failRemove = true;
    await expectLater(actions.remove(first), throwsA(isA<AccountFailure>()));
    expect(container.read(provider).requireValue.single.title, 'Bread');
    transport.failRemove = false;
    await actions.remove(first);
    expect(container.read(provider).requireValue, isEmpty);
  });
}

class _Transport implements NetworkCallsRepository {
  final reads = <String>[];
  final writes = <Object?>[];
  var malformed = false, failRemove = false;
  final _rows = <Map<String, dynamic>>[
    {'id': '1', 'title': 'Bread', 'where': 'Shoprite', 'status': 'open'},
  ];

  Map<String, dynamic> get _space => {
    'modules': [
      {'key': 'shopping', 'items': malformed ? null : _rows},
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
    reads.add(path);
    return ApiResponse<T>.success(_space as T);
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
    expect(path, '/home/space-action/family/');
    writes.add(data);
    final body = data as Map<String, dynamic>;
    switch (body['action']) {
      case 'add':
        _rows.add({
          ...(body['fields'] as Map<String, dynamic>),
          'id': '2',
          'status': 'open',
        });
      case 'status':
        _rows.firstWhere((row) => row['id'] == body['item'])['status'] =
            body['status'];
      case 'count':
        final row = _rows.firstWhere((row) => row['id'] == body['item']);
        row['count'] = (row['count'] as int? ?? 0) + 1;
      case 'remove':
        if (failRemove) {
          return ApiResponse.error(
            'Forbidden',
            failureType: NetworkFailureType.forbidden,
          );
        }
        _rows.removeWhere((row) => row['id'] == body['item']);
      default:
        fail('Unexpected shopping action');
    }
    return ApiResponse<T>.success(_space as T);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
