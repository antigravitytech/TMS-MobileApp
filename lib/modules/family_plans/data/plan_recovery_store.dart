import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_response.dart';
import '../../../core/services/secure_storage_service.dart';
import '../../authentication/domain/account.dart';
import '../domain/family_plan.dart';

final planRecoveryStoreProvider =
    Provider<PlanRecoveryStore Function(String, String, String)>(
      (_) => (backend, account, workspace) {
        final parts = jsonEncode([backend, account, workspace]);
        return SecurePlanRecoveryStore(
          'pending_family_plan.v1.${sha256.convert(utf8.encode(parts))}',
        );
      },
    );

abstract interface class PlanRecoveryStore {
  Future<PendingPlan?> load();
  Future<void> save(PendingPlan pending);
  Future<void> clear();
}

class SecurePlanRecoveryStore implements PlanRecoveryStore {
  const SecurePlanRecoveryStore(this.key);
  final String key;

  @override
  Future<PendingPlan?> load() => _storage(() async {
    final raw = await SecureStorageService.getString(key: key);
    if (raw == null) return null;
    final row = jsonDecode(raw) as Map<String, dynamic>;
    return (
      projectId: row['projectId'] as String,
      dueDate: row['dueDate'] as String,
      steps: [
        // Drafts saved before stages had one milestone per step.
        for (final (i, step) in (row['steps'] as List).indexed)
          (
            title: step['title'] as String,
            assignee: step['assignee'] as String,
            milestone: step['milestone'] as String? ?? step['title'] as String,
            position: step['position'] as int? ?? i,
            due: step['due'] as String? ?? row['dueDate'] as String,
          ),
      ],
    );
  });

  @override
  Future<void> save(PendingPlan pending) => _storage(
    () => SecureStorageService.setString(
      key: key,
      value: jsonEncode({
        'projectId': pending.projectId,
        'dueDate': pending.dueDate,
        'steps': [
          for (final step in pending.steps)
            {
              'title': step.title,
              'assignee': step.assignee,
              'milestone': step.milestone,
              'position': step.position,
              'due': step.due,
            },
        ],
      }),
    ),
  );

  @override
  Future<void> clear() => _storage(() => SecureStorageService.remove(key: key));

  Future<T> _storage<T>(Future<T> Function() operation) async {
    try {
      return await operation();
    } catch (_) {
      throw const AccountFailure(NetworkFailureType.unknown);
    }
  }
}
