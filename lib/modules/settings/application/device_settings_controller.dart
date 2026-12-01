import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/environment.dart';
import '../../../core/services/alert_tone_service.dart';
import '../data/device_settings_store.dart';
import '../domain/alert_preferences.dart';
import '../domain/blocked_person.dart';

/// Sounds & alerts, kept on this device.
final alertPreferencesProvider =
    NotifierProvider<AlertPreferencesNotifier, AlertPreferences>(
      AlertPreferencesNotifier.new,
    );

class AlertPreferencesNotifier extends Notifier<AlertPreferences> {
  @override
  AlertPreferences build() => DeviceSettingsStore.alerts();

  Future<void> _set(AlertPreferences next) {
    state = next;
    return DeviceSettingsStore.saveAlerts(next);
  }

  Future<void> setSound(bool on) => _set(state.copyWith(sound: on));

  Future<void> setVibrate(bool on) async {
    await _set(state.copyWith(vibrate: on));
    if (on) await AlertToneService.instance.buzz();
  }

  /// Moves the slider without saving; [saveVolume] stores the final value.
  void dragVolume(double value) =>
      state = state.copyWith(volume: value.clamp(0, 1));

  Future<void> saveVolume() async {
    await DeviceSettingsStore.saveAlerts(state);
    await preview('notifications');
  }

  Future<void> setEvent(String event, bool on) => _set(
    state.copyWith(
      muted: on ? ({...state.muted}..remove(event)) : {...state.muted, event},
    ),
  );

  /// Plays an event's tone at the chosen volume.
  Future<void> preview(String event) async {
    final tone = alertEvents[event];
    if (tone == null || !state.sound) return;
    final tones = AlertToneService.instance;
    if (state.vibrate) await tones.buzz();
    await tones.play(tone, volume: state.volume);
  }
}

/// People I've blocked from direct messages, kept on this device until the
/// backend stores blocks.
final blockedPeopleProvider =
    NotifierProvider<BlockedPeopleNotifier, List<BlockedPerson>>(
      BlockedPeopleNotifier.new,
    );

class BlockedPeopleNotifier extends Notifier<List<BlockedPerson>> {
  @override
  List<BlockedPerson> build() {
    final stored = DeviceSettingsStore.blocked();
    if (stored != null) return stored;
    if (ref.read(environmentProvider).isLive) return const [];
    // Reference people so the preview shows the list.
    final now = DateTime.now();
    return [
      BlockedPerson(
        id: 'preview-tunde',
        name: 'Tunde Bakare',
        detail: 'Sales',
        blockedAt: now.subtract(const Duration(days: 12)),
      ),
      BlockedPerson(
        id: 'preview-grace',
        name: 'Grace Eze',
        detail: 'Vendor',
        blockedAt: now.subtract(const Duration(days: 40)),
      ),
    ];
  }

  Future<void> _set(List<BlockedPerson> people) {
    state = people;
    return DeviceSettingsStore.saveBlocked(people);
  }

  bool isBlocked(String id) => state.any((p) => p.id == id);

  Future<void> block(BlockedPerson person) =>
      _set([person, ...state.where((p) => p.id != person.id)]);

  /// Unblocks [id] and returns who it was, to show and to undo.
  Future<(BlockedPerson, int)?> unblock(String id) async {
    final index = state.indexWhere((p) => p.id == id);
    if (index < 0) return null;
    final person = state[index];
    await _set([...state]..removeAt(index));
    return (person, index);
  }

  Future<void> restore(BlockedPerson person, int index) {
    if (isBlocked(person.id)) return Future.value();
    final next = [...state]..insert(index.clamp(0, state.length), person);
    return _set(next);
  }
}
