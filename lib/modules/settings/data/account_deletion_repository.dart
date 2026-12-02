import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Sends a request to delete the signed-in account.
abstract interface class AccountDeletionRepository {
  Future<void> requestDeletion({required String reason, String details = ''});
}

final accountDeletionRepositoryProvider = Provider<AccountDeletionRepository>(
  (ref) => const PendingAccountDeletionRepository(),
);

/// Stands in until the backend deletion endpoint is available: it waits like
/// a network call and always succeeds, without contacting the server.
// TODO(account-deletion): replace with a live implementation that posts the
// reason to the backend endpoint through networkCallsRepositoryProvider.
class PendingAccountDeletionRepository implements AccountDeletionRepository {
  const PendingAccountDeletionRepository();

  @override
  Future<void> requestDeletion({required String reason, String details = ''}) =>
      Future.delayed(const Duration(seconds: 2));
}
