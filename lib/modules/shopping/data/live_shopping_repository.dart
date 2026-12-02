part of 'shopping_repository.dart';

class LiveShoppingRepository implements ShoppingRepository {
  const LiveShoppingRepository(this._network, {required this.workspace});

  final NetworkCallsRepository _network;
  final AccountWorkspace? workspace;

  AccountWorkspace _family(String id) {
    final active = workspace;
    if (active?.id != id || active?.kind != 'family') {
      throw const AccountFailure(NetworkFailureType.forbidden);
    }
    return active!;
  }

  List<WorkspaceRecord> _items(AccountWorkspace space, Object? payload) {
    try {
      final modules = (payload as Map<String, dynamic>)['modules'] as List;
      final shopping = modules.cast<Map<String, dynamic>>().firstWhere(
        (module) => module['key'] == 'shopping',
        orElse: () => throw const FormatException('Missing shopping module'),
      );
      final rows = (shopping['items'] as List).cast<Map<String, dynamic>>();
      final projected = projectLiveWorkspace(
        LiveHomeData(space, {
          'space': {
            'modules': [shopping],
          },
        }, const {}),
      ).items(WorkspaceSection.shopping);
      final byId = {for (final row in rows) row['id'] as String: row};
      return [for (final item in projected) _details(item, byId[item.id]!)];
    } on TypeError {
      throw const AccountFailure(NetworkFailureType.invalidResponse);
    } on FormatException {
      throw const AccountFailure(NetworkFailureType.invalidResponse);
    }
  }

  WorkspaceRecord _details(WorkspaceRecord item, Map<String, dynamic> row) {
    final quantity = row['count'] as int?;
    return item.copyWith(
      fields: {
        ...item.fields,
        'store': row['where'] as String? ?? '',
        if (quantity != null && quantity > 0) 'quantity': '$quantity',
      },
    );
  }

  @override
  Future<List<WorkspaceRecord>> load(String workspaceId) async {
    final space = _family(workspaceId);
    return _items(
      space,
      accountPayload(
        await _network.get<Object?>(
          '/home/get-space/${Uri.encodeComponent(space.id)}/',
        ),
      ),
    );
  }

  Future<List<WorkspaceRecord>> _act(
    String workspaceId,
    Map<String, Object?> payload,
  ) async {
    final space = _family(workspaceId);
    return _items(
      space,
      accountPayload(
        await _network.post<Object?>(
          '/home/space-action/${Uri.encodeComponent(space.id)}/',
          data: {'module': 'shopping', ...payload},
        ),
      ),
    );
  }

  @override
  Future<List<WorkspaceRecord>> add(
    String workspaceId,
    String title,
    String store,
    ShoppingItemDetails details,
  ) => _act(workspaceId, {
    'action': 'add',
    'fields': {
      'title': title,
      if (store.isNotEmpty) 'where': store,
      'count': ?details.quantity,
      if (details.category.isNotEmpty) 'group': details.category,
    },
  });

  @override
  Future<List<WorkspaceRecord>> incrementQuantity(
    String workspaceId,
    WorkspaceRecord item,
  ) => _act(workspaceId, {'action': 'count', 'item': item.id});

  @override
  Future<List<WorkspaceRecord>> remove(
    String workspaceId,
    WorkspaceRecord item,
  ) => _act(workspaceId, {'action': 'remove', 'item': item.id});

  @override
  Future<List<WorkspaceRecord>> setStatus(
    String workspaceId,
    WorkspaceRecord item,
    WorkspaceStatus status,
  ) => _act(workspaceId, {
    'action': 'status',
    'item': item.id,
    'status': switch (status) {
      WorkspaceStatus.done => 'done',
      WorkspaceStatus.inProgress => 'doing',
      WorkspaceStatus.todo => 'open',
      _ => throw const AccountFailure(NetworkFailureType.validation),
    },
  });
}
