import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_response.dart';
import '../../authentication/application/account_session.dart';
import '../../authentication/domain/account.dart';
import '../data/account_deletion_repository.dart';

/// Why someone is leaving. The names are the catalog keys; [code] is what
/// the server records.
enum DeletionReason {
  notUseful('not_useful'),
  tooComplex('too_complex'),
  privacy('privacy'),
  anotherApp('another_app'),
  tooManyNotifications('too_many_notifications'),
  other('other');

  const DeletionReason(this.code);

  final String code;
}

enum DeletionStatus { editing, sending, deleted, failed }

class DeleteAccountState {
  const DeleteAccountState({
    this.reason,
    this.details = '',
    this.understood = false,
    this.status = DeletionStatus.editing,
    this.failure,
  });

  final DeletionReason? reason;
  final String details;
  final bool understood;
  final DeletionStatus status;

  /// Why the last attempt failed, for the screen's message.
  final NetworkFailureType? failure;

  bool get busy => status == DeletionStatus.sending;
  bool get deleted => status == DeletionStatus.deleted;

  /// "Other" needs a few words so the reason means something.
  bool get canSubmit =>
      !busy &&
      !deleted &&
      reason != null &&
      understood &&
      (reason != DeletionReason.other || details.trim().isNotEmpty);

  DeleteAccountState copyWith({
    DeletionReason? reason,
    String? details,
    bool? understood,
    DeletionStatus? status,
    NetworkFailureType? failure,
  }) => DeleteAccountState(
    reason: reason ?? this.reason,
    details: details ?? this.details,
    understood: understood ?? this.understood,
    status: status ?? this.status,
    failure: failure,
  );
}

final deleteAccountProvider =
    NotifierProvider.autoDispose<DeleteAccountController, DeleteAccountState>(
      DeleteAccountController.new,
    );

class DeleteAccountController extends Notifier<DeleteAccountState> {
  @override
  DeleteAccountState build() => const DeleteAccountState();

  bool get _locked => state.busy || state.deleted;

  void choose(DeletionReason reason) {
    if (!_locked) state = state.copyWith(reason: reason);
  }

  void describe(String details) {
    if (!_locked) state = state.copyWith(details: details);
  }

  void understand(bool value) {
    if (!_locked) state = state.copyWith(understood: value);
  }

  /// The reason as the server records it: the reason's code, then any
  /// details, e.g. `another_app: Moving teams`.
  String get _reason {
    final details = state.details.trim();
    final code = state.reason!.code;
    return details.isEmpty ? code : '$code: $details';
  }

  /// Deletes the account once; true when the server confirmed it. The
  /// session is then dead on the server, so the screen signs out. A `401`
  /// (already deleted or expired) ends the session here.
  Future<bool> submit() async {
    if (!state.canSubmit) return false;
    state = state.copyWith(status: DeletionStatus.sending);
    try {
      await guardSession(
        ref,
        () => ref
            .read(accountDeletionRepositoryProvider)
            .deleteAccount(reason: _reason),
      );
      if (ref.mounted) state = state.copyWith(status: DeletionStatus.deleted);
      return true;
    } catch (error) {
      if (ref.mounted) {
        state = state.copyWith(
          status: DeletionStatus.failed,
          failure: error is AccountFailure
              ? error.type
              : NetworkFailureType.unknown,
        );
      }
      return false;
    }
  }
}
