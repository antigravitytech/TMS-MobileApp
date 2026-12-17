part of 'voice_repository.dart';

/// Matches what was said against the catalog on the phone, for previews
/// without a backend: each destination's title, synonyms and examples, and
/// its actions' examples. Enum values said aloud, such as "returned" or
/// "dark", fill the matching params.
class MockVoiceRepository implements VoiceRepository {
  const MockVoiceRepository(this._catalog, {this.kind});

  final Future<VoiceCatalog> Function() _catalog;

  /// The active workspace's kind; Business when unknown.
  final String? kind;

  static final _search = RegExp(
    r'^(?:please\s+)?(?:search(?:\s+for)?|find|look\s+(?:for|up))\s+(.+)$',
    caseSensitive: false,
  );

  @override
  Future<VoiceCommand> resolve(VoiceRequest request) async {
    final catalog = await _catalog();
    final said = request.transcript.trim();
    final words = voiceWords(said);
    final phrase = words.join(' ');
    if (phrase == 'back' || phrase == 'go back') {
      return const VoiceCommand(
        action: 'go_back',
        confidence: 1,
        matched: true,
      );
    }
    if (const [
      'sign out',
      'sign me out',
      'log out',
      'log me out',
      'logout',
    ].any((p) => ' $phrase '.contains(' $p '))) {
      return const VoiceCommand(
        action: 'sign_out',
        confidence: .9,
        matched: true,
      );
    }
    if (_search.firstMatch(said) case final m?) {
      final query = m.group(1)!.replaceAll(RegExp(r'[.?!]+$'), '').trim();
      if (query.isNotEmpty) {
        return VoiceCommand(
          destination: 'search',
          params: {'query': query},
          confidence: .9,
          matched: true,
        );
      }
    }

    final spoken = words.where((w) => !_stop.contains(w)).toSet();
    if (spoken.isEmpty) return const VoiceCommand.unmatched();
    ({VoiceDestination place, String? action, double score})? best;
    for (final place in catalog.destinations.values) {
      if (!place.availableIn(kind ?? 'business', live: false)) continue;
      for (final (text, action) in [
        (place.title, null),
        for (final s in place.synonyms) (s, null),
        for (final e in place.examples) (e, null),
        for (final a in place.actions.values)
          for (final e in a.examples) (e, a.key),
      ]) {
        final score = _score(spoken, text);
        if (score > (best?.score ?? 0)) {
          best = (place: place, action: action, score: score);
        }
      }
    }
    if (best == null || best.score < .5) return const VoiceCommand.unmatched();
    return VoiceCommand(
      destination: best.place.key,
      action: best.action,
      params: _enums(phrase, {
        ...best.place.params,
        ...?best.place.actions[best.action]?.params,
      }),
      confidence: best.score.clamp(0, 1),
      matched: true,
    );
  }

  /// How much of [text] was said, and how much of what was said it covers.
  static double _score(Set<String> spoken, String text) {
    final words = voiceWords(text).where((w) => !_stop.contains(w)).toSet();
    if (words.isEmpty) return 0;
    final shared = words.where(spoken.contains).length;
    if (shared == 0) return 0;
    return .6 * shared / words.length + .4 * shared / spoken.length;
  }

  /// Enum values said aloud, such as "high" for `priority`.
  static Map<String, Object> _enums(
    String phrase,
    Map<String, VoiceParam> params,
  ) => {
    for (final MapEntry(:key, :value) in params.entries)
      if (value.type == 'enum')
        key: ?value.values
            .where(
              (v) => ' $phrase '.contains(
                ' ${voiceWords(v.replaceAll('_', ' ')).join(' ')} ',
              ),
            )
            .firstOrNull,
  };

  static const _stop = {
    'a',
    'an',
    'the',
    'my',
    'me',
    'i',
    'to',
    'for',
    'of',
    'on',
    'in',
    'and',
    'please',
    'open',
    'show',
    'go',
    'take',
    'can',
    'you',
    'what',
    'whats',
    'is',
    'it',
    'up',
    'page',
    'want',
    'let',
    'see',
    'with',
    'all',
  };
}
