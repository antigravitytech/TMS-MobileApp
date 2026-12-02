part of 'bills_repository.dart';

/// Bills in the on-device workspace store.
class MockBillsRepository implements BillsRepository {
  const MockBillsRepository(this._store, this._directory);

  final LocalWorkspaces _store;
  final Future<WorkspaceDirectory> Function() _directory;

  @override
  Future<List<WorkspaceRecord>> load(String workspaceId) async {
    final space = (await _directory()).workspaces
        .where((w) => w.id == workspaceId)
        .firstOrNull;
    return space?.items(WorkspaceSection.bills).toList() ?? const [];
  }

  @override
  Future<List<WorkspaceRecord>> add(String workspaceId, BillDraft draft) async {
    await _store.saveRecord(
      workspaceId,
      WorkspaceRecord(
        id: '',
        section: WorkspaceSection.bills,
        title: draft.name,
        amount: draft.amount,
        date: draft.due,
        points: 0,
        fields: {
          'billKind': 'other',
          if (draft.dueText.isNotEmpty) 'dueText': draft.dueText,
        },
      ),
    );
    return load(workspaceId);
  }

  @override
  Future<List<WorkspaceRecord>> pay(
    String workspaceId,
    WorkspaceRecord bill,
    int amount,
  ) async {
    await _store.recordPayment(workspaceId, bill.id, amount);
    return load(workspaceId);
  }
}
