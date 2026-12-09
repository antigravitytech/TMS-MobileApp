import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../shared/design/design_tokens.dart';
import '../../../../shared/kit/build_progress.dart';

/// Shown right after sign-in while the account, workspaces and today's
/// dashboard load. Each step ticks off as its data arrives, paced so every
/// step is seen, then [onDone] opens the app without a tap.
class SignInLoading extends StatefulWidget {
  const SignInLoading({
    super.key,
    required this.name,
    required this.done,
    required this.onDone,
  });
  final String name;

  /// How many of the three steps have finished loading.
  final int done;
  final VoidCallback onDone;

  static const steps = ['account', 'workspaces', 'home'];

  @override
  State<SignInLoading> createState() => _SignInLoadingState();
}

class _SignInLoadingState extends State<SignInLoading>
    with TickerProviderStateMixin {
  static const _stepPace = Duration(milliseconds: 650);
  late final _entrance = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  )..forward();
  late final _halo = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 14),
  )..repeat();
  Timer? _timer;
  int _shown = 0;
  bool _finished = false;

  @override
  void initState() {
    super.initState();
    _schedule();
  }

  @override
  void didUpdateWidget(SignInLoading old) {
    super.didUpdateWidget(old);
    _schedule();
  }

  /// Ticks one step at a time toward what has actually loaded, then hands
  /// over once every step shows as done.
  void _schedule() {
    if (_timer?.isActive ?? false) return;
    final total = SignInLoading.steps.length;
    if (_shown < widget.done.clamp(0, total)) {
      _timer = Timer(_stepPace, () {
        if (!mounted) return;
        setState(() => _shown++);
        _schedule();
      });
    } else if (_shown == total && !_finished) {
      _timer = Timer(_stepPace, () {
        if (!mounted || _finished) return;
        _finished = true;
        widget.onDone();
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _entrance.dispose();
    _halo.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.disableAnimationsOf(context);
    return Scaffold(
      backgroundColor: context.background,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: AnimatedBuilder(
              animation: Listenable.merge([_entrance, _halo]),
              builder: (context, _) {
                final ms = still ? 1e4 : _entrance.value * 900;
                double phase(double start, double duration) => DesignMotion
                    .curve
                    .transform(((ms - start) / duration).clamp(0, 1));
                Widget rise(int delay, Widget child) {
                  final t = phase(delay.toDouble(), 550);
                  return Opacity(
                    opacity: t,
                    child: Transform.translate(
                      offset: Offset(0, 14 * (1 - t)),
                      child: child,
                    ),
                  );
                }

                final scale = ms < 300
                    ? .5 + .58 * phase(0, 300)
                    : 1.08 - .08 * phase(300, 200);
                final steps = SignInLoading.steps;
                return ListView(
                  shrinkWrap: true,
                  padding: const EdgeInsets.fromLTRB(20, 48, 20, 16),
                  children: [
                    Center(
                      child: Opacity(
                        opacity: phase(0, 300),
                        child: Transform.scale(
                          scale: scale,
                          child: TweenAnimationBuilder<double>(
                            tween: Tween(end: _shown / steps.length),
                            duration: DesignMotion.duration(
                              context,
                              const Duration(milliseconds: 400),
                            ),
                            curve: DesignMotion.curve,
                            builder: (context, progress, _) => BuildRing(
                              progress: progress,
                              turn: still ? 0 : _halo.value,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 34),
                    rise(
                      60,
                      Text(
                        context.tr('sign_in.loading_title'),
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 28,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -.7,
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    rise(
                      120,
                      Text(
                        context.tr(
                          'sign_in.loading_greeting',
                          namedArgs: {'name': widget.name},
                        ),
                        textAlign: TextAlign.center,
                        style: TextStyle(color: context.muted),
                      ),
                    ),
                    const SizedBox(height: 30),
                    for (final (index, key) in steps.indexed)
                      rise(
                        180 + 60 * index,
                        BuildStep(
                          label: context.tr('sign_in.loading_$key'),
                          state: _shown.compareTo(index),
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}
