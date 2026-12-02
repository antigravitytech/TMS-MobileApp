/// Where one kind of update reaches me.
typedef NoticeChannels = ({bool inApp, bool email});

/// The events on Settings › Notifications, grouped as they are shown. Keys
/// are the server's preference events and stay as data.
const notificationEventGroups = {
  'work': ['assigned', 'submitted', 'returned', 'approved', 'date'],
  'people': ['mention', 'chat', 'access', 'invite'],
  'routines': ['routine', 'reminder', 'birthday'],
};

/// The server's defaults, used for the preview and for missing rows.
const _defaults = <String, NoticeChannels>{
  'assigned': (inApp: true, email: true),
  'submitted': (inApp: true, email: true),
  'returned': (inApp: true, email: true),
  'approved': (inApp: true, email: false),
  'date': (inApp: true, email: true),
  'mention': (inApp: true, email: false),
  'access': (inApp: true, email: false),
  'invite': (inApp: true, email: true),
  'routine': (inApp: true, email: false),
  'chat': (inApp: true, email: false),
  'reminder': (inApp: true, email: true),
  'birthday': (inApp: true, email: false),
  'digest': (inApp: false, email: true),
};

/// My notification matrix for the active workspace and the daily digest.
class NotificationPreferences {
  const NotificationPreferences({
    this.events = _defaults,
    this.digestEnabled = true,
    this.digestTime = '09:00',
  });

  factory NotificationPreferences.fromJson(Map<String, dynamic> json) =>
      NotificationPreferences(
        events: {
          for (final e in (json['events'] as List).cast<Map<String, dynamic>>())
            e['event'] as String: (
              inApp: e['in_app'] as bool,
              email: e['email'] as bool,
            ),
        },
        digestEnabled: json['digest_enabled'] as bool? ?? true,
        digestTime: json['digest_time'] as String? ?? '09:00',
      );

  final Map<String, NoticeChannels> events;
  final bool digestEnabled;

  /// `HH:MM` in the workspace's timezone.
  final String digestTime;

  NoticeChannels of(String event) =>
      events[event] ?? _defaults[event] ?? (inApp: true, email: false);

  NotificationPreferences copyWith({
    Map<String, NoticeChannels>? events,
    bool? digestEnabled,
    String? digestTime,
  }) => NotificationPreferences(
    events: events ?? this.events,
    digestEnabled: digestEnabled ?? this.digestEnabled,
    digestTime: digestTime ?? this.digestTime,
  );

  Map<String, dynamic> toJson() => {
    'events': [
      for (final MapEntry(:key, :value) in events.entries)
        {'event': key, 'in_app': value.inApp, 'email': value.email},
    ],
    'digest_enabled': digestEnabled,
    'digest_time': digestTime,
  };
}
