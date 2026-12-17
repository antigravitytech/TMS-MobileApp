/// Lower-case words without punctuation, for comparing spoken names.
List<String> voiceWords(String text) => [
  for (final word in text.toLowerCase().split(RegExp(r"[^a-z0-9']+")))
    if (word.isNotEmpty) word.replaceAll("'", ''),
];

/// The item whose name best matches [spoken], or null when none is close.
///
/// Voice gives names as the person said them, such as "the logo task" for
/// "Logo refresh" or "Tunde" for "Tunde Bakare". An exact name wins, then a
/// name that holds every spoken word, then the one sharing the most words.
T? bestVoiceMatch<T>(
  String spoken,
  Iterable<T> items,
  String Function(T) nameOf,
) {
  final wanted = voiceWords(spoken).where((w) => !_filler.contains(w)).toList();
  if (wanted.isEmpty) return null;
  final phrase = wanted.join(' ');
  T? best;
  var bestScore = 0.0;
  for (final item in items) {
    final words = voiceWords(nameOf(item));
    if (words.isEmpty) continue;
    final name = words.join(' ');
    final shared = wanted.where(words.contains).length;
    final score = name == phrase
        ? 3.0
        : shared == wanted.length
        ? 2 + shared / words.length
        : name.contains(phrase)
        ? 1.9
        : shared / wanted.length;
    if (score > bestScore) {
      best = item;
      bestScore = score;
    }
  }
  return bestScore >= .5 ? best : null;
}

/// Words that don't name anything, as in "open the logo task".
const _filler = {'the', 'a', 'an', 'my', 'our', 'task', 'project', 'team'};

/// [spoken] without filler words, to send to a search.
String voiceSearchTerm(String spoken) =>
    voiceWords(spoken).where((w) => !_filler.contains(w)).join(' ');
