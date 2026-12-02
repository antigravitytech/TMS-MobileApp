import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/environment.dart';
import '../../authentication/application/account_session.dart';
import '../../workspace/domain/local_workspace.dart';
import '../data/invoice_recovery_store.dart';

class InvoiceDocumentPending implements Exception {
  const InvoiceDocumentPending(this.record, {required this.stored});
  final WorkspaceRecord record;
  final bool stored;
}

class InvoiceRecoveryUnavailable implements Exception {
  const InvoiceRecoveryUnavailable();
}

final invoiceRecoveryProvider =
    AsyncNotifierProvider.family<
      InvoiceRecovery,
      Map<String, WorkspaceRecord>,
      String
    >(InvoiceRecovery.new, retry: (_, _) => null);

class InvoiceRecovery extends AsyncNotifier<Map<String, WorkspaceRecord>> {
  InvoiceRecovery(this.workspaceId);
  final String workspaceId;
  InvoiceRecoveryScope? _scope;

  @override
  Future<Map<String, WorkspaceRecord>> build() async {
    final env = ref.watch(environmentProvider);
    final account = ref.watch(
      accountSessionProvider.select((value) => value?.id),
    );
    final store = ref.watch(invoiceRecoveryStoreProvider);
    if (!env.isLive || account == null) {
      _scope = null;
      return const {};
    }
    final scope = _scope = (
      backend: env.apiBaseUrl,
      account: account,
      workspace: workspaceId,
    );
    try {
      return await store.load(scope);
    } catch (_) {
      throw const InvoiceRecoveryUnavailable();
    }
  }

  Future<bool> stage(WorkspaceRecord record) =>
      _save({...state.requireValue, record.id: record});

  Future<void> complete(String id) async {
    final current = state.value;
    if (current == null || !current.containsKey(id)) return;
    await _save({...current}..remove(id));
  }

  Future<bool> _save(Map<String, WorkspaceRecord> records) async {
    final scope = _scope;
    state = AsyncData(Map.unmodifiable(records));
    if (scope == null) return false;
    try {
      await ref.read(invoiceRecoveryStoreProvider).save(scope, records);
      return true;
    } on Exception {
      // The open app can still recover the document if the device write fails.
      return false;
    }
  }
}
