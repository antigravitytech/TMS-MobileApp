import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/environment.dart';
import '../../authentication/application/account_actions.dart';

/// How hard a new password is to guess, shown as a four-part meter.
enum PasswordStrength { none, weak, fair, good, strong }

PasswordStrength passwordStrength(String value) {
  if (value.isEmpty) return PasswordStrength.none;
  if (value.length < 8) return PasswordStrength.weak;
  final variety = [
    RegExp('[a-z]'),
    RegExp('[A-Z]'),
    RegExp(r'\d'),
    RegExp(r'[^A-Za-z0-9]'),
  ].where((pattern) => pattern.hasMatch(value)).length;
  final score = variety + (value.length >= 12 ? 1 : 0);
  return switch (score) {
    <= 1 => PasswordStrength.weak,
    2 => PasswordStrength.fair,
    3 => PasswordStrength.good,
    _ => PasswordStrength.strong,
  };
}

/// What happened when a Password & email form was sent. A server failure is
/// thrown as an `AccountFailure` instead.
enum SecurityResult {
  done,
  needCurrent,
  tooShort,
  tooLong,
  sameAsCurrent,
  invalidEmail,
  sameEmail,
}

class SecurityState {
  const SecurityState({
    this.passwordBusy = false,
    this.emailBusy = false,
    this.sentTo,
  });

  final bool passwordBusy, emailBusy;

  /// The address a confirmation link went to.
  final String? sentTo;
}

final securitySettingsProvider =
    NotifierProvider.autoDispose<SecuritySettings, SecurityState>(
      SecuritySettings.new,
    );

class SecuritySettings extends Notifier<SecurityState> {
  static final _email = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$');

  @override
  SecurityState build() => const SecurityState();

  bool get _live => ref.read(environmentProvider).isLive;

  /// Changes my password. In live mode every session ends, including this
  /// one, so the screen should send me to sign in.
  Future<SecurityResult> changePassword(String current, String next) async {
    if (state.passwordBusy) return SecurityResult.done;
    if (current.isEmpty) return SecurityResult.needCurrent;
    if (next.length < 8) return SecurityResult.tooShort;
    if (next.length > 128) return SecurityResult.tooLong;
    if (next == current) return SecurityResult.sameAsCurrent;
    state = SecurityState(passwordBusy: true, sentTo: state.sentTo);
    try {
      await _submit(AccountAction.changePassword, {
        'current_password': current,
        'password': next,
      });
      return SecurityResult.done;
    } finally {
      if (ref.mounted) state = SecurityState(sentTo: state.sentTo);
    }
  }

  Future<SecurityResult> requestEmailChange(
    String email,
    String password,
    String currentEmail,
  ) async {
    final address = email.trim();
    if (state.emailBusy) return SecurityResult.done;
    if (!_email.hasMatch(address)) return SecurityResult.invalidEmail;
    if (address.toLowerCase() == currentEmail.toLowerCase()) {
      return SecurityResult.sameEmail;
    }
    if (password.isEmpty) return SecurityResult.needCurrent;
    state = SecurityState(emailBusy: true, sentTo: state.sentTo);
    try {
      await _submit(AccountAction.requestEmailChange, {
        'email': address,
        'password': password,
      });
      if (ref.mounted) state = SecurityState(sentTo: address);
      return SecurityResult.done;
    } finally {
      if (ref.mounted && state.emailBusy) {
        state = SecurityState(sentTo: state.sentTo);
      }
    }
  }

  void dismissSent() => state = SecurityState(
    passwordBusy: state.passwordBusy,
    emailBusy: state.emailBusy,
  );

  Future<void> _submit(AccountAction action, Map<String, String> fields) {
    if (!_live) {
      // The preview has no account; it shows the flow without sending.
      return Future.delayed(const Duration(milliseconds: 650));
    }
    return ref.read(accountActionsProvider).submit(action, fields);
  }
}
