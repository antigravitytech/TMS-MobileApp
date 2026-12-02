import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/services/device_auth_service.dart';
import '../data/device_settings_store.dart';

typedef BiometricLockState = ({bool enabled, bool locked, bool busy});

final biometricLockProvider =
    NotifierProvider<BiometricLock, BiometricLockState>(BiometricLock.new);

class BiometricLock extends Notifier<BiometricLockState> {
  int _backgroundRevision = 0;

  /// Whether this lock has already asked on its own. Opening or returning to
  /// the app asks once; after that the user taps Unlock to try again.
  bool _prompted = false;

  DeviceAuthService get _auth => ref.read(deviceAuthServiceProvider);

  @override
  BiometricLockState build() {
    final enabled =
        ref.watch(deviceAuthServiceProvider).supported &&
        DeviceSettingsStore.biometricUnlock();
    return (enabled: enabled, locked: enabled, busy: false);
  }

  void lockOnBackground() {
    // The system's own prompt can hide the app; that isn't leaving it, so
    // it mustn't re-arm the automatic prompt and loop.
    if (!state.busy) _prompted = false;
    _backgroundRevision++;
    if (state.enabled && !state.locked) {
      state = (enabled: true, locked: true, busy: state.busy);
    }
  }

  Future<DeviceAuthResult> setEnabled(bool enabled, String reason) async {
    if (state.busy || state.locked || state.enabled == enabled) {
      return DeviceAuthResult.cancelled;
    }
    final revision = _backgroundRevision;
    state = (enabled: state.enabled, locked: false, busy: true);
    try {
      if (enabled) {
        final result = await _auth.verify(reason, biometricOnly: true);
        if (!ref.mounted || revision != _backgroundRevision) {
          return DeviceAuthResult.cancelled;
        }
        if (result != DeviceAuthResult.verified) return result;
      }
      await DeviceSettingsStore.saveBiometricUnlock(enabled);
      if (ref.mounted) {
        state = (
          enabled: enabled,
          locked: enabled && revision != _backgroundRevision,
          busy: false,
        );
      }
      return DeviceAuthResult.verified;
    } on StateError {
      return DeviceAuthResult.failed;
    } finally {
      _finish();
    }
  }

  /// Asks for the fingerprint, face or screen lock without a tap, once per
  /// lock. Null when it has already asked or there is nothing to unlock.
  Future<DeviceAuthResult?> unlockOnOpen(String reason) async {
    if (_prompted || !state.locked || state.busy) return null;
    _prompted = true;
    return unlock(reason);
  }

  Future<DeviceAuthResult> unlock(String reason) async {
    if (!state.locked || state.busy) return DeviceAuthResult.cancelled;
    final revision = _backgroundRevision;
    state = (enabled: true, locked: true, busy: true);
    try {
      final result = await _auth.verify(reason, biometricOnly: false);
      if (!ref.mounted || revision != _backgroundRevision) {
        return DeviceAuthResult.cancelled;
      }
      if (result == DeviceAuthResult.verified) {
        state = (enabled: true, locked: false, busy: false);
      }
      return result;
    } finally {
      _finish();
    }
  }

  void _finish() {
    if (ref.mounted && state.busy) {
      state = (enabled: state.enabled, locked: state.locked, busy: false);
    }
  }
}
