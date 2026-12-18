import 'package:flutter/widgets.dart' show Characters;

/// Someone I've blocked from sending me direct messages.
class BlockedPerson {
  const BlockedPerson({
    required this.id,
    required this.name,
    required this.blockedAt,
    this.detail = '',
    this.photo,
  });

  factory BlockedPerson.fromJson(Map<String, dynamic> json) => BlockedPerson(
    id: json['id'] as String,
    name: json['name'] as String,
    detail: json['detail'] as String? ?? '',
    photo: json['photo'] as String?,
    blockedAt:
        DateTime.tryParse(json['blocked_at'] as String? ?? '') ??
        DateTime.now(),
  );

  final String id, name;

  /// A job title or role, when known.
  final String detail;
  final DateTime blockedAt;

  /// Their profile photo, when they have one.
  final String? photo;

  String get initials => name
      .split(RegExp(r'\s+'))
      .where((part) => part.isNotEmpty)
      .take(2)
      .map((part) => Characters(part).first.toUpperCase())
      .join();

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'detail': detail,
    'blocked_at': blockedAt.toIso8601String(),
    if (photo != null) 'photo': photo,
  };
}
