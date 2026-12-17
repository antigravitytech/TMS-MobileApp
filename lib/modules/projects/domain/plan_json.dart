import 'work_calendar.dart';

/// Reading plan rows that may miss a field or hold an unexpected type, as
/// the web does: every value has a safe stand-in, so one odd row never
/// stops a project from opening.
typedef Json = Map<String, dynamic>;

Json jsonObject(Object? v) => v is Map
    ? v.map((key, value) => MapEntry('$key', value))
    : <String, dynamic>{};

List<Json> jsonRows(Object? v) => [
  if (v is List)
    for (final row in v)
      if (row is Map) jsonObject(row),
];

String jsonText(Object? v, [String fallback = '']) =>
    v is String ? v : fallback;

/// The text, or null when it is missing or empty.
String? jsonMaybe(Object? v) => v is String && v.isNotEmpty ? v : null;

num? jsonNumber(Object? v) => switch (v) {
  final num n => n,
  final String s => num.tryParse(s),
  _ => null,
};

List<String> jsonTexts(Object? v) => [
  if (v is List)
    for (final item in v)
      if (item is String) item,
];

String? isoOrNull(DateTime? d) => d == null ? null : isoDay(d);

extension JsonRow on Json {
  /// Writes [value] when there is one, or when the row already had [key], so
  /// a saved row gains no empty fields the server never sent.
  void put(String key, Object? value) {
    if (value != null || containsKey(key)) this[key] = value;
  }
}

var _sequence = 0;

/// A new row id, unique within this session.
String newPlanId(String prefix) =>
    '$prefix${DateTime.now().millisecondsSinceEpoch.toRadixString(36)}'
    '${(_sequence++).toRadixString(36)}';

/// A line of history: when, and what happened.
class PlanNote {
  PlanNote(this.at, this.text);
  PlanNote.today(this.text) : at = isoDay(today());
  factory PlanNote.fromJson(Json j, String at) =>
      PlanNote(jsonText(j['at'], at), jsonText(j['text'] ?? j['message']));

  /// A date or timestamp, kept as the server wrote it.
  final String at;
  final String text;
  DateTime? get day => parseDay(at);
  Json toJson() => {'at': at, 'text': text};
}
