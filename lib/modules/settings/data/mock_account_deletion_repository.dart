part of 'account_deletion_repository.dart';

/// The local preview has no server account: it waits like a request and
/// succeeds, and the app then signs out as it would after a real deletion.
class MockAccountDeletionRepository implements AccountDeletionRepository {
  const MockAccountDeletionRepository();

  @override
  Future<void> deleteAccount({String reason = ''}) =>
      Future.delayed(const Duration(milliseconds: 900));
}
