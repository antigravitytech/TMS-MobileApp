import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sabi_pipu_tms/core/services/device_auth_service.dart';
import 'package:sabi_pipu_tms/core/services/shared_pref_service.dart';
import 'package:sabi_pipu_tms/modules/settings/application/biometric_lock.dart';
import 'package:sabi_pipu_tms/modules/settings/presentation/widgets/biometric_unlock.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/english_catalog.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late EnglishCatalog catalog;
  late _DeviceAuth device;
  late ProviderContainer container;

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await EasyLocalization.ensureInitialized();
    catalog = await EnglishCatalog.preload();
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await SharedPreferencesService.init();
    device = _DeviceAuth();
    container = ProviderContainer(
      overrides: [deviceAuthServiceProvider.overrideWithValue(device)],
    );
    addTearDown(container.dispose);
  });

  test(
    'only successful biometric verification enables the saved lock',
    () async {
      final lock = container.read(biometricLockProvider.notifier);
      final attempt = lock.setEnabled(true, 'Enable unlock');
      device.complete(DeviceAuthResult.notEnrolled);
      expect(await attempt, DeviceAuthResult.notEnrolled);
      expect(container.read(biometricLockProvider).enabled, isFalse);

      final verified = lock.setEnabled(true, 'Enable unlock');
      device.complete(DeviceAuthResult.verified);
      expect(await verified, DeviceAuthResult.verified);
      expect(device.biometricOnly, isTrue);
      expect(container.read(biometricLockProvider).locked, isFalse);

      final relaunched = ProviderContainer(
        overrides: [deviceAuthServiceProvider.overrideWithValue(device)],
      );
      addTearDown(relaunched.dispose);
      expect(relaunched.read(biometricLockProvider).locked, isTrue);
      expect(await lock.setEnabled(false, ''), DeviceAuthResult.verified);
      relaunched.invalidate(biometricLockProvider);
      expect(relaunched.read(biometricLockProvider).locked, isFalse);
    },
  );

  testWidgets('returning from background hides content until verified', (
    tester,
  ) async {
    final lock = container.read(biometricLockProvider.notifier);
    final enable = lock.setEnabled(true, 'Enable unlock');
    device.complete(DeviceAuthResult.verified);
    await enable;

    final binding = tester.binding;
    binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    addTearDown(
      () => binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed),
    );
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: EasyLocalization(
          supportedLocales: const [Locale('en')],
          path: 'assets/translations',
          assetLoader: catalog,
          saveLocale: false,
          child: Builder(
            builder: (context) => MaterialApp(
              locale: context.locale,
              supportedLocales: context.supportedLocales,
              localizationsDelegates: context.localizationDelegates,
              home: const BiometricUnlockGate(child: Text('Workspace content')),
            ),
          ),
        ),
      ),
    );
    // The lock screen animates continuously, so pump fixed frames.
    Future<void> settle() async {
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    await settle();
    expect(find.text('Workspace content'), findsOneWidget);
    // Opening unlocked asks for nothing.
    expect(device.calls, 1);

    binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    await tester.pump();
    expect(find.text('Workspace content'), findsOneWidget);
    binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await settle();
    expect(find.text('Workspace content'), findsNothing);
    expect(find.text('App locked'), findsOneWidget);

    // Coming back asks straight away, without a tap.
    expect(device.calls, 2);
    expect(device.biometricOnly, isFalse);
    device.complete(DeviceAuthResult.cancelled);
    await settle();
    expect(find.text('App locked'), findsOneWidget);
    // A cancelled prompt isn't repeated on its own.
    expect(device.calls, 2);

    // The system prompt hiding the app doesn't re-arm the automatic prompt.
    await tester.tap(find.text('Unlock app'));
    expect(device.calls, 3);
    binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    device.complete(DeviceAuthResult.verified);
    await settle();
    expect(find.text('App locked'), findsOneWidget);
    expect(device.calls, 3);

    await tester.tap(find.text('Unlock app'));
    device.complete(DeviceAuthResult.verified);
    await settle();
    expect(find.text('Workspace content'), findsOneWidget);
    expect(find.text('App locked'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a cold start asks for the unlock straight away', (tester) async {
    final lock = container.read(biometricLockProvider.notifier);
    final enable = lock.setEnabled(true, 'Enable unlock');
    device.complete(DeviceAuthResult.verified);
    await enable;
    final relaunched = ProviderContainer(
      overrides: [deviceAuthServiceProvider.overrideWithValue(device)],
    );
    addTearDown(relaunched.dispose);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: relaunched,
        child: EasyLocalization(
          supportedLocales: const [Locale('en')],
          path: 'assets/translations',
          assetLoader: catalog,
          saveLocale: false,
          child: Builder(
            builder: (context) => MaterialApp(
              locale: context.locale,
              supportedLocales: context.supportedLocales,
              localizationsDelegates: context.localizationDelegates,
              home: const BiometricUnlockGate(child: Text('Workspace content')),
            ),
          ),
        ),
      ),
    );
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(device.calls, 2);
    device.complete(DeviceAuthResult.verified);
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('Workspace content'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
}

class _DeviceAuth extends DeviceAuthService {
  late bool biometricOnly;
  late Completer<DeviceAuthResult> _response;
  int calls = 0;

  @override
  bool get supported => true;

  @override
  Future<DeviceAuthResult> verify(
    String reason, {
    required bool biometricOnly,
  }) {
    this.biometricOnly = biometricOnly;
    calls++;
    return (_response = Completer<DeviceAuthResult>()).future;
  }

  void complete(DeviceAuthResult result) => _response.complete(result);
}
