import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../authentication/application/account_session.dart';
import '../data/settings_repository.dart';
import '../domain/notification_preferences.dart';
import 'settings_controller.dart';

/// Settings › Notifications. Each change shows at once and is undone if
/// the save fails.
final notificationPreferencesProvider =
    AsyncNotifierProvider.autoDispose<
      NotificationPreferencesNotifier,
      NotificationPreferences
    >(NotificationPreferencesNotifier.new, retry: (_, _) => null);

class NotificationPreferencesNotifier
    extends AsyncNotifier<NotificationPreferences> {
  SettingsRepository get _repository => ref.read(settingsRepositoryProvider);

  @override
  Future<NotificationPreferences> build() => guardSession(
    ref,
    () => ref.watch(settingsRepositoryProvider).preferences(),
  );

  Future<void> setChannel(
    String event, {
    bool? inApp,
    bool? email,
    bool? whatsapp,
  }) {
    final before = state.value;
    if (before == null) return Future.value();
    final current = before.of(event);
    final next = (
      inApp: inApp ?? current.inApp,
      email: email ?? current.email,
      whatsapp: whatsapp ?? current.whatsapp,
    );
    return _apply(
      before.copyWith(events: {...before.events, event: next}),
      () => _repository.savePreferences(events: {event: next}),
    );
  }

  /// Turns the digest on or off. The `digest` event's email follows it, as
  /// the server does when that row is missing.
  Future<void> setDigest({bool? enabled, String? time}) {
    final before = state.value;
    if (before == null) return Future.value();
    final on = enabled ?? before.digestEnabled;
    final digest = before.of('digest');
    final row = (inApp: digest.inApp, email: on, whatsapp: digest.whatsapp);
    return _apply(
      before.copyWith(
        digestEnabled: on,
        digestTime: time,
        events: {...before.events, 'digest': row},
      ),
      () => _repository.savePreferences(
        events: enabled == null ? const {} : {'digest': row},
        digestEnabled: enabled,
        digestTime: time,
      ),
    );
  }

  Future<void> _apply(
    NotificationPreferences next,
    Future<void> Function() save,
  ) async {
    final before = state.value;
    state = AsyncData(next);
    try {
      await guardSession(ref, save);
      // The Settings switches summarise some of these events.
      ref.invalidate(settingsNoticesProvider);
    } catch (_) {
      if (ref.mounted && before != null) state = AsyncData(before);
      rethrow;
    }
  }
}
