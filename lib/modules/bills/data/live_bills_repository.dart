part of 'bills_repository.dart';

/// The family `bills` space module over `/home/get-space` and
/// `/home/space-action`. Money is sent in naira, like every space amount.
class LiveBillsRepository implements BillsRepository {
  const LiveBillsRepository(this._network, {required this.workspace});

  final NetworkCallsRepository _network;
  final AccountWorkspace? workspace;

  AccountWorkspace _family(String id) {
    final active = workspace;
    if (active?.id != id || active?.kind != 'family') {
      throw const AccountFailure(NetworkFailureType.forbidden);
    }
    return active!;
  }

  List<WorkspaceRecord> _bills(AccountWorkspace space, Object? payload) {
    try {
      final modules = (payload as Map<String, dynamic>)['modules'] as List;
      final bills = modules.cast<Map<String, dynamic>>().firstWhere(
        (module) => module['key'] == 'bills',
        orElse: () => throw const FormatException('Missing bills module'),
      );
      return projectLiveWorkspace(
        LiveHomeData(space, {
          'space': {
            'modules': [bills],
          },
        }, const {}),
      ).items(WorkspaceSection.bills).toList();
    } on TypeError {
      throw const AccountFailure(NetworkFailureType.invalidResponse);
    } on FormatException {
      throw const AccountFailure(NetworkFailureType.invalidResponse);
    }
  }

  @override
  Future<List<WorkspaceRecord>> load(String workspaceId) async {
    final space = _family(workspaceId);
    return _bills(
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
    return _bills(
      space,
      accountPayload(
        await _network.post<Object?>(
          '/home/space-action/${Uri.encodeComponent(space.id)}/',
          data: {'module': 'bills', ...payload},
        ),
      ),
    );
  }

  @override
  Future<List<WorkspaceRecord>> add(String workspaceId, BillDraft draft) =>
      _act(workspaceId, {
        'action': 'add',
        'fields': {
          'title': draft.name,
          'amount': spaceAmount(draft.amount),
          'paid': spaceAmount(draft.paid),
          if (draft.due case final due?)
            'due': due.toIso8601String().split('T').first,
          if (draft.note.isNotEmpty) 'note': draft.note,
        },
      });

  @override
  Future<List<WorkspaceRecord>> pay(
    String workspaceId,
    WorkspaceRecord bill,
    int amount,
  ) => _act(workspaceId, {
    'action': 'pay',
    'item': bill.id,
    'amount': spaceAmount(amount),
  });
}
