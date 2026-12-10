part of 'settings_repository.dart';

typedef _Json = Map<String, dynamic>;

/// Workspace notification preferences and my account's appearance.
class LiveSettingsRepository implements SettingsRepository {
  const LiveSettingsRepository(this._network, {this.workspace});

  final NetworkCallsRepository _network;
  final AccountWorkspace? workspace;

  /// The server events each workspace-backed switch stands for.
  static const serverNotices = {
    'reviews_mentions': ['submitted', 'returned', 'approved', 'mention'],
    'daily_report_reminder': ['reminder'],
  };

  String get _ws {
    final id = workspace?.id;
    if (id == null) throw const AccountFailure(NetworkFailureType.forbidden);
    return Uri.encodeComponent(id);
  }

  @override
  Future<NotificationPreferences> preferences() async {
    final body = accountPayload(
      await _network.get<_Json>('/notification/get-preferences/$_ws/'),
    );
    return _parse(() => NotificationPreferences.fromJson(body));
  }

  @override
  Future<void> savePreferences({
    Map<String, NoticeChannels> events = const {},
    bool? digestEnabled,
    String? digestTime,
  }) async {
    accountPayload(
      await _network.put<_Json>(
        '/notification/update-preferences/$_ws/',
        data: {
          'events': [
            for (final MapEntry(:key, :value) in events.entries)
              {
                'event': key,
                'in_app': value.inApp,
                'email': value.email,
                'whatsapp': value.whatsapp,
              },
          ],
          'digest_enabled': ?digestEnabled,
          'digest_time': ?digestTime,
        },
      ),
    );
  }

  @override
  Future<Map<String, bool>> notices() async {
    final events = (await preferences()).events;
    return {
      for (final key in settingsNotices)
        key: switch (serverNotices[key]) {
          final group? => group.any((e) => events[e]?.inApp ?? false),
          null => DeviceNotices.read(key),
        },
    };
  }

  @override
  Future<void> setNotice(String key, bool on) async {
    final group = serverNotices[key];
    if (group == null) return DeviceNotices.write(key, on);
    final current = await preferences();
    await savePreferences(
      events: {
        for (final event in group)
          event: (
            inApp: on,
            email: current.of(event).email,
            whatsapp: current.of(event).whatsapp,
          ),
      },
    );
  }

  @override
  Future<Account> saveAppearance({String? theme, String? language}) async {
    final body = accountPayload(
      await _network.patch<_Json>(
        '/auth/update-profile-json/',
        data: {'theme': ?theme, 'language': ?language},
      ),
    );
    return _parse(() => Account.fromJson(body));
  }

  static T _parse<T>(T Function() read) {
    try {
      return read();
    } on TypeError {
      throw const AccountFailure(NetworkFailureType.invalidResponse);
    } on FormatException {
      throw const AccountFailure(NetworkFailureType.invalidResponse);
    }
  }
}
