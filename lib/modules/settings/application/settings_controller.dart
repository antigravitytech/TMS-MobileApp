import 'package:flutter/material.dart' show ThemeMode;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/environment.dart';
import '../../../core/services/shared_pref_service.dart';
import '../../authentication/application/account_session.dart';
import '../../authentication/domain/account.dart';
import '../../onboarding/data/profile_setup_repository.dart';
import '../data/settings_repository.dart';

/// The notification switches. A change shows at once and is undone if the
/// save fails.
final settingsNoticesProvider =
    AsyncNotifierProvider.autoDispose<SettingsNotices, Map<String, bool>>(
      SettingsNotices.new,
      retry: (_, _) => null,
    );

class SettingsNotices extends AsyncNotifier<Map<String, bool>> {
  @override
  Future<Map<String, bool>> build() =>
      guardSession(ref, () => ref.watch(settingsRepositoryProvider).notices());

  Future<void> toggle(String key, bool on) async {
    final before = state.value;
    if (before == null) return;
    state = AsyncData({...before, key: on});
    try {
      await guardSession(
        ref,
        () => ref.read(settingsRepositoryProvider).setNotice(key, on),
      );
    } catch (_) {
      if (ref.mounted) state = AsyncData(before);
      rethrow;
    }
  }
}

final themePreferenceProvider = NotifierProvider<ThemePreference, ThemeMode?>(
  ThemePreference.new,
);

final appThemeModeProvider = Provider<ThemeMode>((ref) {
  final preference = ref.watch(themePreferenceProvider);
  if (preference != null) return preference;
  if (!ref.watch(environmentProvider).isLive) return ThemeMode.dark;
  return switch (ref.watch(
    accountSessionProvider.select((account) => account?.theme),
  )) {
    'light' => ThemeMode.light,
    'dark' => ThemeMode.dark,
    _ => ThemeMode.system,
  };
});

class ThemePreference extends Notifier<ThemeMode?> {
  static final _key = SharedKeys.themeMode.name;

  @override
  ThemeMode? build() => switch (SharedPreferencesService.getString(key: _key)) {
    'light' => ThemeMode.light,
    'dark' => ThemeMode.dark,
    'system' => ThemeMode.system,
    _ => null,
  };

  Future<void> select(ThemeMode mode) {
    state = mode;
    return SharedPreferencesService.setString(key: _key, value: mode.name);
  }
}

final settingsActionsProvider = Provider.autoDispose(SettingsActions.new);

/// Saves account-level changes made on the settings page.
class SettingsActions {
  const SettingsActions(this._ref);
  final Ref _ref;

  Future<void> saveProfile(String first, String last, String job) async {
    final account = await guardSession(
      _ref,
      () => _ref
          .read(profileSetupRepositoryProvider)
          .saveProfile(first, last, job, null),
    );
    if (account != null) {
      _ref.read(accountSessionProvider.notifier).update(account);
    }
  }

  /// Applies the device preference immediately and syncs explicit live choices.
  Future<void> saveTheme(ThemeMode mode) async {
    final local = _ref.read(themePreferenceProvider.notifier).select(mode);
    if (!_ref.read(environmentProvider).isLive || mode == ThemeMode.system) {
      return local;
    }
    await Future.wait([local, _syncTheme(mode)]);
  }

  Future<void> _syncTheme(ThemeMode mode) async {
    try {
      await _appearance(theme: mode.name);
    } on AccountFailure {
      // Account sync is best effort. The device preference is saved separately.
    }
  }

  Future<void> saveLanguage(String tag) => _appearance(language: tag);

  Future<void> _appearance({String? theme, String? language}) async {
    if (theme == null && language == null) return;
    final account = await guardSession(
      _ref,
      () => _ref
          .read(settingsRepositoryProvider)
          .saveAppearance(theme: theme, language: language),
    );
    if (account != null) {
      _ref.read(accountSessionProvider.notifier).update(account);
    }
  }

  Future<void> signOut() =>
      _ref.read(accountSessionProvider.notifier).signOut();
}
