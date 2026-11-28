import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/app_language.dart';

/// Outcome of picking a language, so the screen can apply it or explain.
enum LanguagePick { unchanged, apply, pending }

/// The language picked on the Language screen and the search filter.
class LanguageSelection {
  const LanguageSelection({required this.code, this.query = ''});
  final String code, query;
}

final languageSelectionProvider = NotifierProvider.autoDispose
    .family<LanguageSelectionController, LanguageSelection, String>(
      LanguageSelectionController.new,
    );

class LanguageSelectionController extends Notifier<LanguageSelection> {
  LanguageSelectionController(this.current);

  /// The active locale's language code when the screen opened.
  final String current;

  @override
  LanguageSelection build() => LanguageSelection(code: current);

  void search(String query) =>
      state = LanguageSelection(code: state.code, query: query.trim());

  /// Selects [language]. Only languages with a catalog can be applied; the
  /// rest stay selected as a preview until their translations ship.
  LanguagePick pick(AppLanguage language, Set<String> supported) {
    if (language.code == state.code) return LanguagePick.unchanged;
    state = LanguageSelection(code: language.code, query: state.query);
    return supported.contains(language.code)
        ? LanguagePick.apply
        : LanguagePick.pending;
  }

  List<AppLanguage> visible(String Function(AppLanguage) englishName) {
    final q = state.query.toLowerCase();
    if (q.isEmpty) return appLanguages;
    return [
      for (final l in appLanguages)
        if ('${l.native} ${englishName(l)} ${l.code}'.toLowerCase().contains(q))
          l,
    ];
  }
}
