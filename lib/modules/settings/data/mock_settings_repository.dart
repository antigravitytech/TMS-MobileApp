part of 'settings_repository.dart';

/// Keeps every switch on the device; there's no account to save to.
class MockSettingsRepository implements SettingsRepository {
  @override
  Future<Map<String, bool>> notices() async => {
    for (final key in settingsNotices) key: DeviceNotices.read(key),
  };

  @override
  Future<void> setNotice(String key, bool on) => DeviceNotices.write(key, on);

  static const _key = 'settings.notification_preferences';

  @override
  Future<NotificationPreferences> preferences() async =>
      readDeviceJson(_key, NotificationPreferences.fromJson) ??
      const NotificationPreferences();

  @override
  Future<void> savePreferences({
    Map<String, NoticeChannels> events = const {},
    bool? digestEnabled,
    String? digestTime,
  }) async {
    final current = await preferences();
    await writeDeviceJson(
      _key,
      current
          .copyWith(
            events: {...current.events, ...events},
            digestEnabled: digestEnabled,
            digestTime: digestTime,
          )
          .toJson(),
    );
  }

  @override
  Future<Account?> saveAppearance({String? theme, String? language}) async =>
      null;
}
