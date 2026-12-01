import 'dart:convert';

import '../../../core/services/shared_pref_service.dart';
import '../domain/alert_preferences.dart';
import '../domain/blocked_person.dart';

/// Reads JSON kept on the device; null when missing or unreadable.
T? readDeviceJson<T>(String key, T Function(Map<String, dynamic>) read) {
  final raw = SharedPreferencesService.getString(key: key);
  if (raw == null || raw.isEmpty) return null;
  try {
    return read(jsonDecode(raw) as Map<String, dynamic>);
  } on Object {
    return null;
  }
}

/// Writes JSON without logging it, since it can hold names.
Future<void> writeDeviceJson(String key, Object value) =>
    SharedPreferencesService.setString(key: key, value: jsonEncode(value));

/// Sounds & alerts and Blocked people, which have no server home and stay on
/// this phone in both data modes.
abstract final class DeviceSettingsStore {
  static const _alerts = 'settings.alerts';
  static const _blocked = 'settings.blocked_people';
  static const _biometricUnlock = 'settings.biometric_unlock';

  static bool biometricUnlock() =>
      SharedPreferencesService.getBool(key: _biometricUnlock);

  static Future<void> saveBiometricUnlock(bool value) =>
      SharedPreferencesService.setBool(key: _biometricUnlock, value: value);

  /// The old Settings switch that the sounds page replaced.
  static const _legacySound = 'settings.notice.sounds_vibration';

  static AlertPreferences alerts() =>
      readDeviceJson(_alerts, AlertPreferences.fromJson) ??
      AlertPreferences(
        sound:
            !SharedPreferencesService.containsKey(key: _legacySound) ||
            SharedPreferencesService.getBool(key: _legacySound),
      );

  static Future<void> saveAlerts(AlertPreferences value) =>
      writeDeviceJson(_alerts, value.toJson());

  /// Null until something has been saved, so a preview can seed its list.
  static List<BlockedPerson>? blocked() => readDeviceJson(
    _blocked,
    (json) => [
      for (final p in (json['people'] as List).cast<Map<String, dynamic>>())
        BlockedPerson.fromJson(p),
    ],
  );

  static Future<void> saveBlocked(List<BlockedPerson> people) =>
      writeDeviceJson(_blocked, {
        'people': [for (final p in people) p.toJson()],
      });
}
