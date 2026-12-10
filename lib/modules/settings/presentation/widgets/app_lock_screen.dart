import 'dart:math' as math;

import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../shared/design/design_tokens.dart';
import '../../../../shared/design/tms_icons.dart';
import '../../../../shared/widgets/tms_button.dart';

part 'app_lock_motion.dart';

/// The cover shown while the app is locked: a breathing biometric emblem
/// over slowly drifting glows, with the unlock action below.
///
/// [error] is a translation key; when it changes the emblem shakes and
/// turns red. Every loop stops when the system asks for reduced motion.
class AppLockScreen extends StatefulWidget {
  const AppLockScreen({
    super.key,
    required this.busy,
    required this.onUnlock,
    this.error,
  });

  final bool busy;
  final String? error;
  final VoidCallback onUnlock;

  @override
  State<AppLockScreen> createState() => _AppLockScreenState();
}

class _AppLockScreenState extends State<AppLockScreen>
    with TickerProviderStateMixin {
  late final _entry = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );
  late final _loop = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 6),
  );
  late final _shake = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 480),
  );
  bool _still = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _still = MediaQuery.disableAnimationsOf(context);
    if (_still) {
      _entry.value = 1;
      _loop.stop();
    } else {
      if (!_entry.isAnimating && _entry.value == 0) _entry.forward();
      if (!_loop.isAnimating) _loop.repeat();
    }
  }

  @override
  void didUpdateWidget(AppLockScreen old) {
    super.didUpdateWidget(old);
    if (widget.error != null && widget.error != old.error && !_still) {
      _shake.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _entry.dispose();
    _loop.dispose();
    _shake.dispose();
    super.dispose();
  }

  /// Fades and lifts a piece in after [start] (0–1) of the entry.
  Widget _rise(double start, Widget child) {
    final curve = CurvedAnimation(
      parent: _entry,
      curve: Interval(
        start,
        math.min(1, start + .5),
        curve: DesignMotion.curve,
      ),
    );
    return AnimatedBuilder(
      animation: curve,
      builder: (_, child) => Opacity(
        opacity: curve.value,
        child: Transform.translate(
          offset: Offset(0, 18 * (1 - curve.value)),
          child: child,
        ),
      ),
      child: child,
    );
  }

  @override
  Widget build(BuildContext context) {
    final failed = widget.error != null;
    final accent = failed ? DesignColor.red : DesignColor.purple;
    return Scaffold(
      backgroundColor: context.background,
      body: Stack(
        fit: StackFit.expand,
        children: [
          _Glows(loop: _loop, accent: accent),
          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(DesignSpace.page),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 360),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _rise(0, const _SecuredPill()),
                      const SizedBox(height: 44),
                      AnimatedBuilder(
                        animation: Listenable.merge([_entry, _shake]),
                        builder: (_, child) {
                          final t = _shake.value;
                          final scale = Curves.easeOutBack.transform(
                            Interval(0, .7).transform(_entry.value),
                          );
                          return Transform.translate(
                            offset: Offset(
                              math.sin(t * math.pi * 6) * 10 * (1 - t),
                              0,
                            ),
                            child: Transform.scale(
                              scale: .6 + .4 * scale,
                              child: Opacity(
                                opacity: _entry.value.clamp(0, 1),
                                child: child,
                              ),
                            ),
                          );
                        },
                        child: _Emblem(
                          loop: _loop,
                          busy: widget.busy,
                          failed: failed,
                          onTap: widget.busy ? null : widget.onUnlock,
                        ),
                      ),
                      const SizedBox(height: 40),
                      _rise(
                        .25,
                        Text(
                          context.tr('settings.biometrics.locked'),
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 28,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -.6,
                          ),
                        ),
                      ),
                      const SizedBox(height: DesignSpace.label),
                      _rise(
                        .35,
                        Text(
                          context.tr('settings.biometrics.lock_detail'),
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 15,
                            height: 1.45,
                            color: context.muted,
                          ),
                        ),
                      ),
                      AnimatedSize(
                        duration: DesignMotion.duration(
                          context,
                          DesignMotion.fast,
                        ),
                        curve: DesignMotion.curve,
                        child: failed
                            ? Padding(
                                padding: const EdgeInsets.only(
                                  top: DesignSpace.field,
                                ),
                                child: _ErrorNote(widget.error!),
                              )
                            : const SizedBox(width: double.infinity),
                      ),
                      const SizedBox(height: 32),
                      _rise(
                        .45,
                        TmsButton(
                          label: context.tr('settings.biometrics.unlock'),
                          busy: widget.busy,
                          busyLabel: context.tr(
                            'settings.biometrics.unlocking',
                          ),
                          trailingIcon: TmsIcons.fingerprint,
                          onPressed: widget.busy ? null : widget.onUnlock,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// "Secured by your device", with a lock.
class _SecuredPill extends StatelessWidget {
  const _SecuredPill();

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
    decoration: BoxDecoration(
      color: context.panel.withValues(alpha: .7),
      border: Border.all(color: context.outline),
      borderRadius: BorderRadius.circular(20),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 8,
      children: [
        Icon(TmsIcons.lock, size: 15, color: context.lavender),
        Text(
          context.tr('settings.biometrics.secured'),
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
            color: context.muted,
          ),
        ),
      ],
    ),
  );
}

/// Why the last unlock didn't work.
class _ErrorNote extends StatelessWidget {
  const _ErrorNote(this.messageKey);
  final String messageKey;

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    child: Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: DesignColor.red.withValues(alpha: .1),
        border: Border.all(color: DesignColor.red.withValues(alpha: .3)),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 10,
        children: [
          const Icon(TmsIcons.info, size: 18, color: DesignColor.red),
          Expanded(
            child: Text(
              context.tr(messageKey),
              style: const TextStyle(fontSize: 13.5, height: 1.4),
            ),
          ),
        ],
      ),
    ),
  );
}
