import 'dart:async';

import '../../../core/network/api_response.dart';
import '../data/auth_repository.dart';
import '../domain/account.dart';
import 'account_session.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../workspace/application/local_workspaces.dart';
import '../../workspace/domain/workspace_kind.dart';

final signInProvider =
    NotifierProvider.autoDispose<SignInNotifier, SignInStatus>(
      SignInNotifier.new,
    );

enum SignInStatus {
  idle,
  busy,
  signedIn,

  /// The account exists but no workspace is approved yet, so the server
  /// gave no session. Sign-in retries in the background.
  awaitingApproval,

  /// Every workspace was declined.
  declined,
}

enum SignInResult {
  ignored,
  invalidCredentials,
  preview,
  authenticated,
  awaitingApproval,
}

class SignInNotifier extends Notifier<SignInStatus> {
  static const _recheck = Duration(seconds: 30);

  /// The server's message for [SignInStatus.awaitingApproval] or
  /// [SignInStatus.declined], naming the workspace.
  String? approvalDetail;

  // Held in memory only while the waiting page is open, to retry sign-in
  // once the workspace is approved. Never stored.
  ({String email, String password, bool remember})? _held;
  Timer? _timer;

  @override
  SignInStatus build() {
    ref.onDispose(_release);
    return SignInStatus.idle;
  }

  Future<SignInResult> signIn({
    required String email,
    required String password,
    required Duration delay,
    required bool remember,
  }) async {
    if (state != SignInStatus.idle) return SignInResult.ignored;
    if (!email.contains('@') || password.isEmpty) {
      return SignInResult.invalidCredentials;
    }
    state = SignInStatus.busy;
    final session = ref.read(accountSessionProvider.notifier);
    final Account? account;
    try {
      account = await ref
          .read(authRepositoryProvider)
          .signIn(email.trim(), password, remember, delay);
      if (account != null) session.update(account, newSession: true);
    } on AccountFailure catch (error) {
      if (!ref.mounted) rethrow;
      if (error.awaitingApproval || error.declined) {
        _held = (email: email.trim(), password: password, remember: remember);
        _wait(error);
        return SignInResult.awaitingApproval;
      }
      state = SignInStatus.idle;
      rethrow;
    } catch (_) {
      if (ref.mounted) state = SignInStatus.idle;
      throw const AccountFailure(NetworkFailureType.unknown);
    }
    if (!ref.mounted) return SignInResult.ignored;
    return account == null ? SignInResult.preview : SignInResult.authenticated;
  }

  void showSignedIn() => state = SignInStatus.signedIn;

  void _wait(AccountFailure error) {
    approvalDetail = error.detail;
    state = error.declined
        ? SignInStatus.declined
        : SignInStatus.awaitingApproval;
    _timer?.cancel();
    if (!error.declined) _timer = Timer(_recheck, checkApproval);
  }

  /// Tries the held sign-in again: approved opens the app as a normal
  /// sign-in; still waiting checks again later.
  Future<void> checkApproval() async {
    final held = _held;
    if (held == null || state != SignInStatus.awaitingApproval) return;
    _timer?.cancel();
    try {
      final account = await ref
          .read(authRepositoryProvider)
          .signIn(held.email, held.password, held.remember, Duration.zero);
      if (!ref.mounted || _held == null) return;
      _release();
      if (account != null) {
        ref
            .read(accountSessionProvider.notifier)
            .update(account, newSession: true);
      }
      state = SignInStatus.signedIn;
    } on AccountFailure catch (error) {
      if (!ref.mounted || _held == null) return;
      if (error.awaitingApproval || error.declined) {
        _wait(error);
      } else {
        // A network blip: keep the page and try again later.
        _timer = Timer(_recheck, checkApproval);
      }
    } catch (_) {
      if (ref.mounted && _held != null) _timer = Timer(_recheck, checkApproval);
    }
  }

  /// Leaves the waiting page: forgets the held sign-in.
  void leaveApproval() {
    _release();
    approvalDetail = null;
    state = SignInStatus.idle;
  }

  void _release() {
    _timer?.cancel();
    _timer = null;
    _held = null;
  }

  Future<void> enterDemo(WorkspaceKind kind) =>
      ref.read(localWorkspacesProvider.notifier).enterDemo(kind.name);
}
