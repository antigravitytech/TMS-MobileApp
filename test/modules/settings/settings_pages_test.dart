import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sabi_pipu_tms/core/config/environment.dart';
import 'package:sabi_pipu_tms/core/network/network_calls_repository.dart';
import 'package:sabi_pipu_tms/core/services/alert_tone_service.dart';
import 'package:sabi_pipu_tms/core/services/shared_pref_service.dart';
import 'package:sabi_pipu_tms/modules/settings/application/birthday_settings_controller.dart';
import 'package:sabi_pipu_tms/modules/settings/application/device_settings_controller.dart';
import 'package:sabi_pipu_tms/modules/settings/application/notification_preferences_controller.dart';
import 'package:sabi_pipu_tms/modules/settings/application/profile_settings_controller.dart';
import 'package:sabi_pipu_tms/modules/settings/application/security_settings_controller.dart';
import 'package:sabi_pipu_tms/modules/workspace/application/workspace_preview.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await SharedPreferencesService.init();
  });

  ProviderContainer preview() => ProviderContainer.test(
    overrides: [
      networkCallsRepositoryProvider.overrideWith(
        (_) => fail('The preview contacted the network'),
      ),
    ],
  );

  test('password strength rises with length and variety', () {
    expect(passwordStrength(''), PasswordStrength.none);
    expect(passwordStrength('Ab1!'), PasswordStrength.weak);
    expect(passwordStrength('abcdefgh'), PasswordStrength.weak);
    expect(passwordStrength('abcdefg1'), PasswordStrength.fair);
    expect(passwordStrength('Abcdefg1'), PasswordStrength.good);
    expect(passwordStrength('Abcdefg1!xyz'), PasswordStrength.strong);
  });

  test('password and email forms check input before sending', () async {
    final c = preview();
    final sub = c.listen(securitySettingsProvider, (_, _) {});
    addTearDown(sub.close);
    final security = c.read(securitySettingsProvider.notifier);
    expect(
      await security.changePassword('', 'new-pass-1'),
      SecurityResult.needCurrent,
    );
    expect(
      await security.changePassword('old', 'short'),
      SecurityResult.tooShort,
    );
    expect(
      await security.changePassword('same-pass', 'same-pass'),
      SecurityResult.sameAsCurrent,
    );
    expect(
      await security.requestEmailChange('nope', 'pw', 'me@acme.co'),
      SecurityResult.invalidEmail,
    );
    expect(
      await security.requestEmailChange('ME@acme.co', 'pw', 'me@acme.co'),
      SecurityResult.sameEmail,
    );
    expect(
      await security.requestEmailChange('new@acme.co', '', 'me@acme.co'),
      SecurityResult.needCurrent,
    );
    expect(
      await security.requestEmailChange(' new@acme.co ', 'pw', 'me@acme.co'),
      SecurityResult.done,
    );
    expect(c.read(securitySettingsProvider).sentTo, 'new@acme.co');
    security.dismissSent();
    expect(c.read(securitySettingsProvider).sentTo, isNull);
  });

  test(
    'birthday keeps the day inside the month and refuses the future',
    () async {
      final c = preview();
      final sub = c.listen(birthdaySettingsProvider, (_, _) {});
      addTearDown(sub.close);
      expect(c.read(storedBirthdayProvider).date, DateTime(1997, 11, 23));
      final birthday = c.read(birthdaySettingsProvider.notifier)
        ..setDay(31)
        ..setMonth(4);
      expect(c.read(birthdaySettingsProvider).day, 30);
      birthday
        ..setMonth(2)
        ..setYear(2001);
      expect(c.read(birthdaySettingsProvider).day, 28);
      birthday.setYear(DateTime.now().year);
      birthday
        ..setMonth(12)
        ..setDay(31);
      final today = DateTime.now();
      if (DateTime(today.year, 12, 31).isAfter(today)) {
        expect(await birthday.save(), BirthdaySave.future);
      }
      birthday
        ..setYear(1990)
        ..setVisible(false);
      expect(await birthday.save(), BirthdaySave.saved);
      expect(c.read(storedBirthdayProvider), (
        date: DateTime(1990, 12, 31),
        visible: false,
      ));
      expect(await birthday.remove(), BirthdaySave.removed);
      expect(c.read(storedBirthdayProvider).date, isNull);
      expect(c.read(birthdaySettingsProvider).date, isNull);
      expect(await birthday.save(), BirthdaySave.incomplete);
    },
  );

  test('the preview profile saves department and phone', () async {
    final c = preview();
    final sub = c.listen(profileSettingsProvider, (_, _) {});
    addTearDown(sub.close);
    final profile = c.read(profileSettingsProvider.notifier);
    expect(
      c.read(profileSettingsProvider)[ProfileField.department],
      'Engineering',
    );
    profile
      ..set(ProfileField.department, 'Design')
      ..set(ProfileField.phone, '');
    expect(await profile.save(), ProfileSave.saved);
    final state = c.read(workspacePreviewProvider);
    expect(state.department, 'Design');
    expect(state.phone, isEmpty);
    expect(c.read(profileSettingsProvider).dirty, isFalse);
  });

  test('preview notification preferences stay on the device', () async {
    final c = preview();
    final sub = c.listen(notificationPreferencesProvider, (_, _) {});
    addTearDown(sub.close);
    await c.read(notificationPreferencesProvider.future);
    final notices = c.read(notificationPreferencesProvider.notifier);
    await notices.setChannel('chat', email: true);
    await notices.setDigest(enabled: false, time: '18:00');
    final again = preview();
    final prefs = await again.read(notificationPreferencesProvider.future);
    expect(prefs.of('chat'), (inApp: true, email: true, whatsapp: false));
    expect(prefs.digestEnabled, isFalse);
    expect(prefs.digestTime, '18:00');
  });

  test('sound settings persist and take over the old switch', () async {
    SharedPreferences.setMockInitialValues({
      'settings.notice.sounds_vibration': false,
    });
    await SharedPreferencesService.init();
    final c = preview();
    expect(c.read(alertPreferencesProvider).sound, isFalse);
    final alerts = c.read(alertPreferencesProvider.notifier);
    await alerts.setSound(true);
    await alerts.setEvent('mentions', false);
    alerts.dragVolume(1.4);
    expect(c.read(alertPreferencesProvider).volume, 1);
    final again = preview().read(alertPreferencesProvider);
    expect(again.sound, isTrue);
    expect(again.plays('mentions'), isFalse);
    expect(again.plays('messages'), isTrue);
  });

  test('blocked people: preview seeds, unblock and undo persist', () async {
    final c = preview();
    final people = c.read(blockedPeopleProvider);
    expect(people, hasLength(2));
    final blocked = c.read(blockedPeopleProvider.notifier);
    final removed = await blocked.unblock(people.first.id);
    expect(c.read(blockedPeopleProvider), hasLength(1));
    expect(preview().read(blockedPeopleProvider), hasLength(1));
    await blocked.restore(removed!.$1, removed.$2);
    expect(c.read(blockedPeopleProvider).first.id, people.first.id);
    expect(people.first.initials, 'TB');

    final live = ProviderContainer.test(
      overrides: [
        environmentProvider.overrideWithValue(
          const AppEnvironment(source: DataSource.live),
        ),
      ],
    );
    SharedPreferences.setMockInitialValues({});
    await SharedPreferencesService.init();
    expect(live.read(blockedPeopleProvider), isEmpty);
  });

  test('alert tones render as valid WAV audio', () {
    for (final tone in AlertTone.values) {
      final bytes = AlertToneService.instance.wav(tone);
      final header = ByteData.sublistView(bytes);
      expect(
        String.fromCharCodes(bytes.sublist(0, 4)),
        'RIFF',
        reason: '$tone',
      );
      expect(String.fromCharCodes(bytes.sublist(8, 12)), 'WAVE');
      expect(header.getUint32(24, Endian.little), 22050);
      expect(header.getUint32(40, Endian.little), bytes.length - 44);
      expect(bytes.length, greaterThan(44 + 22050 * 2 * .2));
      expect(bytes.sublist(44).any((b) => b != 0), isTrue);
    }
  });
}
