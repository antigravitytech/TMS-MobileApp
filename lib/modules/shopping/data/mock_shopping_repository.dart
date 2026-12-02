part of 'shopping_repository.dart';

class MockShoppingRepository implements ShoppingRepository {
  const MockShoppingRepository(this._store, this._directory);

  final LocalWorkspaces _store;
  final Future<WorkspaceDirectory> Function() _directory;

  @override
  Future<List<WorkspaceRecord>> load(String workspaceId) async {
    final directory = await _directory();
    final space = directory.workspaces
        .where((w) => w.id == workspaceId)
        .firstOrNull;
    final records = space?.items(WorkspaceSection.shopping) ?? const [];
    final added = records.where(
      (record) => !record.id.startsWith('family-ref-'),
    );
    final seeded = records.where(
      (record) => record.id.startsWith('family-ref-'),
    );
    return [...added.toList().reversed, ...seeded];
  }

  @override
  Future<List<WorkspaceRecord>> add(
    String workspaceId,
    String title,
    String store,
    ShoppingItemDetails details,
  ) async {
    await _store.saveRecord(
      workspaceId,
      WorkspaceRecord(
        id: '',
        section: WorkspaceSection.shopping,
        title: title,
        group: details.category,
        points: 0,
        fields: {
          'store': store,
          'addedByYou': 'true',
          if (details.quantity case final quantity?) 'quantity': '$quantity',
        },
      ),
    );
    return load(workspaceId);
  }

  @override
  Future<List<WorkspaceRecord>> incrementQuantity(
    String workspaceId,
    WorkspaceRecord item,
  ) async {
    await _store.updateRecord(
      workspaceId,
      item.id,
      (record) => record.copyWith(
        fields: {
          ...record.fields,
          'quantity': '${(record.shoppingQuantity ?? 0) + 1}',
        },
      ),
    );
    return load(workspaceId);
  }

  @override
  Future<List<WorkspaceRecord>> remove(
    String workspaceId,
    WorkspaceRecord item,
  ) async {
    await _store.removeRecord(workspaceId, item.id);
    return load(workspaceId);
  }

  @override
  Future<List<WorkspaceRecord>> setStatus(
    String workspaceId,
    WorkspaceRecord item,
    WorkspaceStatus status,
  ) async {
    await _store.updateRecord(
      workspaceId,
      item.id,
      (record) => record.copyWith(status: status),
    );
    return load(workspaceId);
  }
}
