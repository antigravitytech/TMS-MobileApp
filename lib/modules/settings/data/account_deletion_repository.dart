import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/environment.dart';
import '../../../core/network/network_calls_repository.dart';
import '../../authentication/domain/account.dart';

part 'live_account_deletion_repository.dart';
part 'mock_account_deletion_repository.dart';

/// Deletes the signed-in account. The server soft-deletes it at once, so
/// every token stops working and the app has to sign out afterwards.
abstract interface class AccountDeletionRepository {
  /// [reason] is recorded with the deletion; a blank one is left out.
  Future<void> deleteAccount({String reason = ''});
}

final accountDeletionRepositoryProvider = Provider<AccountDeletionRepository>((
  ref,
) {
  if (!ref.watch(environmentProvider).isLive) {
    return const MockAccountDeletionRepository();
  }
  return LiveAccountDeletionRepository(
    ref.watch(networkCallsRepositoryProvider),
  );
});
