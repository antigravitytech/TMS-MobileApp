enum EventProgrammeSegment { before, ceremony, reception, after }

enum EventProgrammeStatus { pending, live, done }

typedef EventProgrammeItem = ({
  String id,
  String title,
  EventProgrammeSegment segment,
  String? start,
  int duration,
  String location,
  String owner,
  String? vendorId,
  String notes,
  bool public,
  EventProgrammeStatus status,
});

typedef EventProgrammeDraft = ({
  String title,
  EventProgrammeSegment segment,
  String start,
  String duration,
  String location,
  String owner,
  String? vendorId,
  String notes,
  bool public,
});

DateTime? eventProgrammeTime(String? start) {
  final match = RegExp(
    r'^([01]\d|2[0-3]):([0-5]\d)(?::[0-5]\d)?$',
  ).firstMatch(start ?? '');
  if (match == null) return null;
  return DateTime(2000, 1, 1, int.parse(match[1]!), int.parse(match[2]!));
}
