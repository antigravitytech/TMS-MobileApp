import 'package:cupertino_ui/cupertino_ui.dart'
    show CupertinoLocalizations, GlobalCupertinoLocalizations;
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:material_ui/material_ui.dart';

import 'locale_fallbacks.dart';

/// The app's localization delegates: easy_localization's translations, then
/// Material, Cupertino and widget copy for every app language, in English
/// when Flutter has none for it.
///
/// Only easy_localization's own delegate is taken from its list. The rest of
/// that list is flutter_localizations' Material and Cupertino delegates,
/// which no longer match the material_ui and cupertino_ui types.
List<LocalizationsDelegate<Object?>> appLocalizationDelegates(
  BuildContext context,
) => [
  context.localizationDelegates.first,
  const FallbackLocalizationsDelegate<MaterialLocalizations>(
    GlobalMaterialLocalizations.delegate,
  ),
  const FallbackLocalizationsDelegate<CupertinoLocalizations>(
    GlobalCupertinoLocalizations.delegate,
  ),
  const FallbackLocalizationsDelegate<WidgetsLocalizations>(
    GlobalWidgetsLocalizations.delegate,
  ),
];
