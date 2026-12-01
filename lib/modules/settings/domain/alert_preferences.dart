import '../../../core/services/alert_tone_service.dart';

/// The events that can make a sound, in display order, with their tone.
const alertEvents = {
  'messages': AlertTone.message,
  'mentions': AlertTone.mention,
  'notifications': AlertTone.notification,
  'tasks': AlertTone.success,
  'reminders': AlertTone.alarm,
  'birthdays': AlertTone.party,
};

/// Sounds & alerts. Like the web app's, these stay on this device.
class AlertPreferences {
  const AlertPreferences({
    this.sound = true,
    this.vibrate = true,
    this.volume = .8,
    this.muted = const {},
  });

  factory AlertPreferences.fromJson(Map<String, dynamic> json) =>
      AlertPreferences(
        sound: json['sound'] as bool? ?? true,
        vibrate: json['vibrate'] as bool? ?? true,
        volume: (json['volume'] as num? ?? .8).toDouble().clamp(0, 1),
        muted: {...(json['muted'] as List? ?? const []).cast<String>()},
      );

  /// The master switch for every tone.
  final bool sound;
  final bool vibrate;

  /// From 0 to 1.
  final double volume;

  /// Keys of [alertEvents] that stay silent.
  final Set<String> muted;

  bool plays(String event) => sound && !muted.contains(event);

  AlertPreferences copyWith({
    bool? sound,
    bool? vibrate,
    double? volume,
    Set<String>? muted,
  }) => AlertPreferences(
    sound: sound ?? this.sound,
    vibrate: vibrate ?? this.vibrate,
    volume: volume ?? this.volume,
    muted: muted ?? this.muted,
  );

  Map<String, dynamic> toJson() => {
    'sound': sound,
    'vibrate': vibrate,
    'volume': volume,
    'muted': muted.toList(),
  };
}
