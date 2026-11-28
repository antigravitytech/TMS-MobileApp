import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/services/secure_storage_service.dart';
import '../../workspace/domain/local_workspace.dart';
import '../../workspace/domain/workspace_kind.dart';

typedef InvoiceRecoveryScope = ({
  String backend,
  String account,
  String workspace,
});

final invoiceRecoveryStoreProvider = Provider<InvoiceRecoveryStore>(
  (_) => const SecureInvoiceRecoveryStore(),
);

abstract interface class InvoiceRecoveryStore {
  Future<Map<String, WorkspaceRecord>> load(InvoiceRecoveryScope scope);
  Future<void> save(
    InvoiceRecoveryScope scope,
    Map<String, WorkspaceRecord> records,
  );
}

class SecureInvoiceRecoveryStore implements InvoiceRecoveryStore {
  const SecureInvoiceRecoveryStore();

  String _key(InvoiceRecoveryScope scope) {
    final parts = jsonEncode([scope.backend, scope.account, scope.workspace]);
    return 'pending_invoices.v1.${sha256.convert(utf8.encode(parts))}';
  }

  @override
  Future<Map<String, WorkspaceRecord>> load(InvoiceRecoveryScope scope) async {
    final raw = await SecureStorageService.getString(key: _key(scope));
    if (raw == null) return const {};
    final json = jsonDecode(raw) as List<dynamic>;
    final records = <String, WorkspaceRecord>{};
    for (final row in json) {
      final record = WorkspaceRecord.fromJson(row as Map<String, dynamic>);
      if (record.id.isEmpty || record.section != WorkspaceSection.invoices) {
        throw const FormatException('Invalid pending invoice');
      }
      records[record.id] = record;
    }
    return Map.unmodifiable(records);
  }

  @override
  Future<void> save(
    InvoiceRecoveryScope scope,
    Map<String, WorkspaceRecord> records,
  ) => records.isEmpty
      ? SecureStorageService.remove(key: _key(scope))
      : SecureStorageService.setString(
          key: _key(scope),
          value: jsonEncode(
            records.values.map((record) => record.toJson()).toList(),
          ),
        );
}
