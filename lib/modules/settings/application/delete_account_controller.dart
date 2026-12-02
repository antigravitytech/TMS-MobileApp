import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/account_deletion_repository.dart';

/// Why someone is leaving; the names are the catalog keys and the values
/// sent with the request.
enum DeletionReason {
  notUseful,
  tooComplex,
  privacy,
  anotherApp,
  tooManyNotifications,
  other,
}

enum DeletionStatus { editing, sending, sent, failed }

class DeleteAccountState {
  const DeleteAccountState({
    this.reason,
    this.details = '',
    this.understood = false,
    this.status = DeletionStatus.editing,
  });

  final DeletionReason? reason;
  final String details;
  final bool understood;
  final DeletionStatus status;

  bool get busy => status == DeletionStatus.sending;
  bool get sent => status == DeletionStatus.sent;

  /// "Other" needs a few words so the reason means something.
  bool get canSubmit =>
      !busy &&
      !sent &&
      reason != null &&
      understood &&
      (reason != DeletionReason.other || details.trim().isNotEmpty);

  DeleteAccountState copyWith({
    DeletionReason? reason,
    String? details,
    bool? understood,
    DeletionStatus? status,
  }) => DeleteAccountState(
    reason: reason ?? this.reason,
    details: details ?? this.details,
    understood: understood ?? this.understood,
    status: status ?? this.status,
  );
}

final deleteAccountProvider =
    NotifierProvider.autoDispose<DeleteAccountController, DeleteAccountState>(
      DeleteAccountController.new,
    );

class DeleteAccountController extends Notifier<DeleteAccountState> {
  @override
  DeleteAccountState build() => const DeleteAccountState();

  bool get _locked => state.busy || state.sent;

  void choose(DeletionReason reason) {
    if (!_locked) state = state.copyWith(reason: reason);
  }

  void describe(String details) {
    if (!_locked) state = state.copyWith(details: details);
  }

  void understand(bool value) {
    if (!_locked) state = state.copyWith(understood: value);
  }

  /// Sends the request once; true when it went through.
  Future<bool> submit() async {
    if (!state.canSubmit) return false;
    state = state.copyWith(status: DeletionStatus.sending);
    try {
      await ref
          .read(accountDeletionRepositoryProvider)
          .requestDeletion(
            reason: state.reason!.name,
            details: state.details.trim(),
          );
      if (ref.mounted) state = state.copyWith(status: DeletionStatus.sent);
      return true;
    } catch (_) {
      if (ref.mounted) state = state.copyWith(status: DeletionStatus.failed);
      return false;
    }
  }
}
