/// What the app sends to `POST /voice/resolve-destination/{workspace_id}/`.
class VoiceRequest {
  const VoiceRequest({
    required this.transcript,
    required this.locale,
    required this.now,
    this.roles = const [],
  });

  final String transcript, locale;

  /// The device's local time, sent with its offset for relative dates.
  final DateTime now;

  /// Roles only the app knows, such as `family_parent`. The backend derives
  /// `member`, `admin` and `desk_staff` from the membership itself.
  final List<String> roles;

  Map<String, Object> toJson() => {
    'transcript': transcript.trim(),
    'locale': locale,
    'now': localIso(now),
    if (roles.isNotEmpty) 'roles': roles,
  };

  /// ISO 8601 with the device's UTC offset, such as
  /// `2026-12-10T09:00:00+01:00`.
  static String localIso(DateTime time) {
    final local = time.toLocal();
    String two(int n) => n.toString().padLeft(2, '0');
    final offset = local.timeZoneOffset;
    final minutes = offset.inMinutes.abs();
    return '${local.year.toString().padLeft(4, '0')}-${two(local.month)}-'
        '${two(local.day)}T${two(local.hour)}:${two(local.minute)}:'
        '${two(local.second)}${offset.isNegative ? '-' : '+'}'
        '${two(minutes ~/ 60)}:${two(minutes % 60)}';
  }
}

/// The destination the backend picked for a transcript.
class VoiceCommand {
  const VoiceCommand({
    this.destination,
    this.action,
    this.params = const {},
    this.confidence = 0,
    this.clarify,
    this.reply,
    this.matched = false,
  });

  /// Nothing fits; [clarify] or [reply] says what to try instead.
  const VoiceCommand.unmatched({this.clarify, this.reply})
    : destination = null,
      action = null,
      params = const {},
      confidence = 0,
      matched = false;

  factory VoiceCommand.fromJson(Map<String, dynamic> json) {
    String? text(Object? value) =>
        value is String && value.trim().isNotEmpty ? value.trim() : null;
    final params = json['params'];
    return VoiceCommand(
      destination: text(json['destination']),
      action: text(json['action']),
      params: params is Map
          ? {
              for (final MapEntry(:key, :value) in params.entries)
                if (key is String && value != null) key: value as Object,
            }
          : const {},
      confidence: switch (json['confidence']) {
        final num n => n.toDouble().clamp(0, 1),
        _ => 0,
      },
      clarify: text(json['clarify']),
      reply: text(json['reply']),
      matched: json['matched'] == true,
    );
  }

  /// A catalog destination key, or null for a global action or no match.
  final String? destination;

  /// An action of [destination], or a global action such as `go_back`.
  final String? action;

  /// Values by param name, already checked against the catalog.
  final Map<String, Object> params;

  final double confidence;
  final String? clarify, reply;
  final bool matched;

  /// What to tell the person when nothing matched.
  String? get message => clarify ?? reply;

  /// A text param, trimmed, or null when missing or blank.
  String? text(String key) => switch (params[key]) {
    final String value when value.trim().isNotEmpty => value.trim(),
    _ => null,
  };

  /// A `YYYY-MM-DD` param as a local date.
  DateTime? date(String key) {
    final value = text(key);
    if (value == null) return null;
    final parsed = DateTime.tryParse(value);
    return parsed == null
        ? null
        : DateTime(parsed.year, parsed.month, parsed.day);
  }

  VoiceCommand copyWith({
    String? action,
    bool clearAction = false,
    Map<String, Object>? params,
  }) => VoiceCommand(
    destination: destination,
    action: clearAction ? null : action ?? this.action,
    params: params ?? this.params,
    confidence: confidence,
    clarify: clarify,
    reply: reply,
    matched: matched,
  );
}
