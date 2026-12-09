import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/services/device_auth_service.dart';
import '../../../../shared/design/design_tokens.dart';
import '../../../../shared/design/design_widgets.dart';
import '../../../../shared/design/tms_icons.dart';
import '../../application/biometric_lock.dart';
import 'app_lock_screen.dart';
import 'settings_ui.dart';

class BiometricUnlockSetting extends ConsumerWidget {
  const BiometricUnlockSetting({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(biometricLockProvider);
    final label = context.tr('settings.biometrics.title');
    return SettingsRow(
      title: label,
      leading: const SettingsIcon(TmsIcons.biometric, DesignColor.teal),
      trailing: SettingsToggle(
        label: label,
        value: state.enabled,
        onChanged: state.busy || state.locked
            ? null
            : (enabled) async {
                final result = await ref
                    .read(biometricLockProvider.notifier)
                    .setEnabled(
                      enabled,
                      context.tr('settings.biometrics.enable_reason'),
                    );
                if (_feedback(result) case final key? when context.mounted) {
                  designToast(context, context.tr(key));
                }
              },
      ),
    );
  }
}

/// Keeps the router mounted while its contents are covered by the app lock.
class BiometricUnlockGate extends ConsumerStatefulWidget {
  const BiometricUnlockGate({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<BiometricUnlockGate> createState() =>
      _BiometricUnlockGateState();
}

class _BiometricUnlockGateState extends ConsumerState<BiometricUnlockGate> {
  late final AppLifecycleListener _lifecycle;
  String? _message;

  @override
  void initState() {
    super.initState();
    // A native authentication dialog can make Flutter inactive by itself.
    _lifecycle = AppLifecycleListener(
      onHide: () => ref.read(biometricLockProvider.notifier).lockOnBackground(),
      onResume: _unlockOnOpen,
    );
    // A cold start opens already locked.
    WidgetsBinding.instance.addPostFrameCallback((_) => _unlockOnOpen());
  }

  /// Prompts straight away when the app is in front, so Face ID or the
  /// fingerprint reader is ready without a tap.
  Future<void> _unlockOnOpen() async {
    if (!mounted ||
        WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed) {
      return;
    }
    final result = await ref
        .read(biometricLockProvider.notifier)
        .unlockOnOpen(context.tr('settings.biometrics.unlock_reason'));
    if (result == null || !mounted) return;
    setState(() => _message = _feedback(result, unlocking: true));
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  Future<void> _unlock() async {
    setState(() => _message = null);
    final result = await ref
        .read(biometricLockProvider.notifier)
        .unlock(context.tr('settings.biometrics.unlock_reason'));
    if (!mounted) return;
    setState(() => _message = _feedback(result, unlocking: true));
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(biometricLockProvider);
    return Stack(
      fit: StackFit.expand,
      children: [
        Offstage(
          offstage: state.locked,
          child: ExcludeFocus(excluding: state.locked, child: widget.child),
        ),
        if (state.locked)
          AppLockScreen(busy: state.busy, error: _message, onUnlock: _unlock),
      ],
    );
  }
}

String? _feedback(DeviceAuthResult result, {bool unlocking = false}) =>
    switch (result) {
      DeviceAuthResult.verified || DeviceAuthResult.cancelled => null,
      DeviceAuthResult.notEnrolled =>
        unlocking
            ? 'settings.biometrics.screen_lock_required'
            : 'settings.biometrics.enrol_first',
      DeviceAuthResult.unavailable => 'settings.biometrics.unavailable',
      DeviceAuthResult.lockedOut => 'settings.biometrics.locked_out',
      DeviceAuthResult.failed => 'settings.biometrics.try_again',
    };
