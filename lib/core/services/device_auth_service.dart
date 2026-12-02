import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:local_auth/local_auth.dart';

final deviceAuthServiceProvider = Provider<DeviceAuthService>(
  (_) => DeviceAuthService(),
);

enum DeviceAuthResult {
  verified,
  cancelled,
  notEnrolled,
  unavailable,
  lockedOut,
  failed,
}

class DeviceAuthService {
  final _auth = LocalAuthentication();

  bool get supported =>
      !kIsWeb &&
      switch (defaultTargetPlatform) {
        TargetPlatform.android || TargetPlatform.iOS => true,
        _ => false,
      };

  Future<DeviceAuthResult> verify(
    String reason, {
    required bool biometricOnly,
  }) async {
    if (!supported) return DeviceAuthResult.unavailable;
    try {
      final verified = await _auth.authenticate(
        localizedReason: reason,
        biometricOnly: biometricOnly,
      );
      return verified ? DeviceAuthResult.verified : DeviceAuthResult.failed;
    } on LocalAuthException catch (error) {
      return switch (error.code) {
        LocalAuthExceptionCode.userCanceled ||
        LocalAuthExceptionCode.systemCanceled => DeviceAuthResult.cancelled,
        LocalAuthExceptionCode.noBiometricsEnrolled ||
        LocalAuthExceptionCode.noCredentialsSet => DeviceAuthResult.notEnrolled,
        LocalAuthExceptionCode.noBiometricHardware =>
          DeviceAuthResult.unavailable,
        LocalAuthExceptionCode.temporaryLockout ||
        LocalAuthExceptionCode.biometricLockout => DeviceAuthResult.lockedOut,
        _ => DeviceAuthResult.failed,
      };
    } on MissingPluginException {
      return DeviceAuthResult.unavailable;
    } on PlatformException {
      return DeviceAuthResult.failed;
    }
  }
}
