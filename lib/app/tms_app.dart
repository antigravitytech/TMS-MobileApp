import '../modules/chat/application/realtime.dart';
import 'package:auto_route/auto_route.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/app_localization_delegates.dart';
import '../l10n/locale_fallbacks.dart';
import '../modules/settings/application/settings_controller.dart';
import '../modules/settings/domain/app_language.dart';
import '../modules/settings/presentation/widgets/biometric_unlock.dart';
import '../modules/settings/presentation/widgets/english_shortcut.dart';
import '../modules/share/presentation/share_target_listener.dart';
import '../router/popup_tracker.dart';
import '../router/router_config.dart';
import '../theme/tms_theme.dart';

class TmsApp extends StatelessWidget {
  const TmsApp({super.key, this.assetLoader = const RootBundleAssetLoader()});

  final AssetLoader assetLoader;

  static const _english = Locale('en');

  /// Every language offered in Settings › Language, English first.
  static final supportedLocales = [
    for (final language in appLanguages) Locale(language.code),
  ];

  @override
  Widget build(BuildContext context) {
    registerFormatFallbacks([
      for (final locale in supportedLocales) locale.languageCode,
    ]);
    return _localization();
  }

  Widget _localization() => EasyLocalization(
    supportedLocales: supportedLocales,
    fallbackLocale: _english,
    useFallbackTranslations: true,
    path: 'assets/translations',
    assetLoader: assetLoader,
    child: const _LocalizedApp(),
  );
}

class _LocalizedApp extends ConsumerWidget {
  const _LocalizedApp();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(realtimeProvider);
    final router = ref.watch(routerConfigProvider);
    final mode = ref.watch(appThemeModeProvider);

    return MaterialApp.router(
      debugShowCheckedModeBanner: false,
      themeMode: mode,
      onGenerateTitle: (context) => context.tr('app.title'),
      routerConfig: router.config(
        navigatorObservers: () => [AutoRouteObserver(), PopupTracker()],
        deepLinkBuilder: ignoreShareLinks,
      ),
      // A way back to English on every screen while another language is on.
      // Shares from other apps open once someone is signed in.
      builder: (context, child) => BiometricUnlockGate(
        child: ShareTargetListener(
          child: EnglishShortcut(child: child ?? const SizedBox()),
        ),
      ),
      locale: context.locale,
      localizationsDelegates: appLocalizationDelegates(context),
      supportedLocales: context.supportedLocales,
      theme: TmsTheme.light,
      darkTheme: TmsTheme.dark,
    );
  }
}
