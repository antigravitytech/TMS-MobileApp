# Localization

Native Flutter screens use `easy_localization`. Edit [en.json](../assets/translations/en.json) for English copy. [main.dart](../lib/main.dart) initializes localization before the first frame. [TmsApp](../lib/app/tms_app.dart) registers every language in [app_language.dart](../lib/modules/settings/domain/app_language.dart) and falls back to English for missing keys.

- Use descriptive dotted keys by feature, such as `tasks.no_tasks_match_this_filter`. Reuse shared keys when the meaning and context match. Read translations with `context.tr(key)` so widgets respond to locale changes.
- Localize navigation, buttons, validation, notifications, empty states, toasts, dialogs, and accessibility labels. Keep user-entered content, preview names and titles, and API codes as data. Resolve controlled labels at the presentation boundary so filtering and sorting use stable values.
- Use named placeholders for dynamic copy and `context.plural` for quantities that change the wording. Keep placeholder names consistent across catalogs. Use the active locale when formatting dates and numbers.
- Return typed failures from data and state layers. Use stable codes for feature-specific messages, such as workspace approval status, and resolve transport failures through `NetworkFailureLocalization` in presentation. Keep raw backend diagnostics and session data out of user-facing copy.
- Use the same catalog when checking changes in mock and live flows. Widget tests can load the English catalog through [EnglishCatalog](../test/support/english_catalog.dart).
- To add a language, add it to `appLanguages`, create a matching JSON catalog, and add its code to the iOS Info.plist. `appLanguages` drives the supported locales and the Language screen.
- Flutter and `intl` have no data for most Nigerian languages. [locale_fallbacks.dart](../lib/l10n/locale_fallbacks.dart) gives those locales English date and number formats and English Material, Cupertino and widget copy, so screens do not crash. Replace these with real month and day names when a language gets them.
- [seed_translations.py](../tool/seed_translations.py) regenerates the non-English catalogs from the web sample's drafts. It copies a translation only when the English text and placeholders match. Run it again after editing `en.json`, and keep hand-written translations in a separate pass so a rerun does not overwrite them.

Review related copy in `web_sample/web/src/i18n/locales/en/`. The web drafts are unreviewed. Have a native speaker check each catalog before release.

See the [easy_localization package guide](https://pub.dev/packages/easy_localization/versions/3.0.8) for catalog syntax and locale handling.

## The way back to English

While the app isn't in English, every screen shows a small floating "EN" tab (`settings/presentation/widgets/english_shortcut.dart`, added in `TmsApp`'s `builder`). It opens Settings › Language, which is reachable before sign-in too. The tab shows "English" (the language's own name from `appLanguages`) with a short hint when the language changes and on a new screen at most once a minute, then shrinks to a globe. People can drag it up, down or to the other side, and the spot is remembered. It sits inside the system's edge-swipe area, and it steps aside on the Language page, while the keyboard is open, and while a dialog, sheet or menu is showing (`router/popup_tracker.dart`).
