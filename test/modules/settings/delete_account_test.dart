import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sabi_pipu_tms/modules/settings/application/delete_account_controller.dart';
import 'package:sabi_pipu_tms/modules/settings/data/account_deletion_repository.dart';

class _Instant implements AccountDeletionRepository {
  final requests = <(String, String)>[];
  @override
  Future<void> requestDeletion({
    required String reason,
    String details = '',
  }) async => requests.add((reason, details));
}

void main() {
  test(
    'a deletion request needs a reason, consent and, for Other, details',
    () async {
      final repo = _Instant();
      final container = ProviderContainer(
        overrides: [accountDeletionRepositoryProvider.overrideWithValue(repo)],
      );
      addTearDown(container.dispose);
      final sub = container.listen(deleteAccountProvider, (_, _) {});
      addTearDown(sub.close);
      final notifier = container.read(deleteAccountProvider.notifier);

      expect(await notifier.submit(), isFalse);
      notifier
        ..choose(DeletionReason.other)
        ..understand(true);
      expect(container.read(deleteAccountProvider).canSubmit, isFalse);
      notifier.describe('  Moving teams  ');

      expect(await notifier.submit(), isTrue);
      expect(repo.requests, [('other', 'Moving teams')]);
      expect(container.read(deleteAccountProvider).sent, isTrue);

      // Once sent, the form is locked and can't be sent again.
      notifier.choose(DeletionReason.privacy);
      expect(await notifier.submit(), isFalse);
      expect(
        container.read(deleteAccountProvider).reason,
        DeletionReason.other,
      );
      expect(repo.requests, hasLength(1));
    },
  );
}
