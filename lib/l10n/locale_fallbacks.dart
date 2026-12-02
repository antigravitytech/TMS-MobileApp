import 'package:flutter/widgets.dart';
import 'package:intl/date_symbol_data_custom.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/date_symbols.dart';
import 'package:intl/date_time_patterns.dart';
import 'package:intl/number_symbols_data.dart';

/// Locale used for formats and system widget copy when Flutter or `intl`
/// has no data for the active language.
const formatFallbackLocale = Locale('en');

final _registered = <String>{};

/// Gives [codes] English date and number formats in `intl`, so
/// `DateFormat(code)` and `NumberFormat(code)` work for languages it lacks.
///
/// Registering adds to `intl`'s tables without replacing other locales.
void registerFormatFallbacks(Iterable<String> codes) {
  final pending = codes.toSet().difference(_registered);
  if (pending.isEmpty) return;
  _registered.addAll(pending);
  final base = formatFallbackLocale.languageCode;
  final symbols = dateTimeSymbolMap()[base]!.serializeToMap();
  final patterns = dateTimePatternMap()[base]!;
  for (final code in pending) {
    if (code == base) continue;
    initializeDateFormattingCustom(
      locale: code,
      symbols: DateSymbols.deserializeFromMap({...symbols, 'NAME': code}),
      patterns: patterns,
    );
    numberFormatSymbols.putIfAbsent(code, () => numberFormatSymbols[base]!);
    compactNumberSymbols.putIfAbsent(code, () => compactNumberSymbols[base]!);
  }
}

/// Loads [inner] for supported locales and [formatFallbackLocale] otherwise,
/// so Material, Cupertino and widget copy exist for every app language.
class FallbackLocalizationsDelegate<T> extends LocalizationsDelegate<T> {
  const FallbackLocalizationsDelegate(this.inner);
  final LocalizationsDelegate<T> inner;

  @override
  bool isSupported(Locale locale) => true;

  @override
  Future<T> load(Locale locale) =>
      inner.load(inner.isSupported(locale) ? locale : formatFallbackLocale);

  @override
  bool shouldReload(FallbackLocalizationsDelegate<T> old) => false;

  @override
  Type get type => T;
}
