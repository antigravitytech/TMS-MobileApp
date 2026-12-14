part of 'account_deletion_repository.dart';

/// `DELETE /auth/delete-account/` with an optional `{"reason": "..."}`.
/// A `401` means the token is gone or the account was already deleted.
class LiveAccountDeletionRepository implements AccountDeletionRepository {
  const LiveAccountDeletionRepository(this._network);

  final NetworkCallsRepository _network;

  @override
  Future<void> deleteAccount({String reason = ''}) async {
    final trimmed = reason.trim();
    accountPayload(
      await _network.delete<Map<String, dynamic>>(
        '/auth/delete-account/',
        data: trimmed.isEmpty ? null : {'reason': trimmed},
      ),
    );
  }
}
