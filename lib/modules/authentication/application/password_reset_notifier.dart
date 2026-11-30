import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_response.dart';
import '../data/auth_repository.dart';
import '../domain/account.dart';

final passwordResetProvider =
    NotifierProvider.autoDispose<PasswordResetNotifier, bool>(
      PasswordResetNotifier.new,
    );

/// What a forgot or reset password step ended with. [failure] carries the
/// backend's typed failure for [PasswordResetResult.failed].
enum PasswordResetResult {
  ignored,
  sent,
  reset,
  invalidEmail,
  missingToken,
  weakPassword,
  mismatch,
  failed,
}

/// Requests a reset link and sets a new password with its token. The state
/// is true while a request runs.
class PasswordResetNotifier extends Notifier<bool> {
  static final _email = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$');
  static const _previewDelay = Duration(milliseconds: 700);

  /// The last backend failure, for [PasswordResetResult.failed].
  AccountFailure? failure;

  @override
  bool build() => false;

  Future<PasswordResetResult> requestLink(String email) async {
    final address = email.trim();
    if (!_email.hasMatch(address)) return PasswordResetResult.invalidEmail;
    return _run(
      PasswordResetResult.sent,
      (repository) => repository.requestReset(address),
    );
  }

  Future<PasswordResetResult> reset({
    required String token,
    required String password,
    required String confirmation,
  }) async {
    final code = token.trim();
    if (code.isEmpty) return PasswordResetResult.missingToken;
    if (password.length < 8 || password.length > 128) {
      return PasswordResetResult.weakPassword;
    }
    if (password != confirmation) return PasswordResetResult.mismatch;
    return _run(
      PasswordResetResult.reset,
      (repository) => repository.confirmReset(code, password),
    );
  }

  Future<PasswordResetResult> _run(
    PasswordResetResult success,
    Future<void> Function(LiveAuthRepository repository) call,
  ) async {
    if (state) return PasswordResetResult.ignored;
    state = true;
    failure = null;
    try {
      // Mock mode has no backend, so the preview simply succeeds.
      final repository = ref.read(authRepositoryProvider);
      if (repository is LiveAuthRepository) {
        await call(repository);
      } else {
        await Future<void>.delayed(_previewDelay);
      }
      return ref.mounted ? success : PasswordResetResult.ignored;
    } on AccountFailure catch (error) {
      failure = error;
      return PasswordResetResult.failed;
    } catch (_) {
      failure = const AccountFailure(NetworkFailureType.unknown);
      return PasswordResetResult.failed;
    } finally {
      if (ref.mounted) state = false;
    }
  }
}
