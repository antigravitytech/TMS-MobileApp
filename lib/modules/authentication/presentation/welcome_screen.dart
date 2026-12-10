import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';

import '../../../router/tms_routes.dart';
import '../../../shared/design/design_tokens.dart';
import '../../../shared/design/tms_icons.dart';
import '../../../shared/animation/slide_up_entrance.dart';
import '../../../shared/widgets/flexible_intrinsic_height.dart';
import 'widgets/welcome_artwork.dart';

export 'splash_screen.dart';

class WelcomeScreen extends StatefulWidget {
  const WelcomeScreen({super.key});
  @override
  State<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends State<WelcomeScreen>
    with TickerProviderStateMixin {
  static const _phrases = [
    'welcome.all_in_one_place',
    'welcome.always_on_target',
    'welcome.reviewed_in_a_swipe',
    'welcome.showing_up_daily',
    'welcome.growing_together',
  ];
  late final AnimationController _orbit, _wave;
  Timer? _phraseTimer;
  int _index = 0;

  @override
  void initState() {
    super.initState();
    _orbit = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 1610),
    );
    _wave = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1630),
      value: 1,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reducedMotion = MediaQuery.disableAnimationsOf(context);
    if (reducedMotion) {
      _orbit.stop();
      _phraseTimer?.cancel();
      _phraseTimer = null;
    } else {
      if (!_orbit.isAnimating) _orbit.repeat();
      _phraseTimer ??= Timer.periodic(
        const Duration(milliseconds: 2600),
        (_) => setState(() => _index = (_index + 1) % _phrases.length),
      );
    }
  }

  @override
  void dispose() {
    _phraseTimer?.cancel();
    _orbit.dispose();
    _wave.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xff10111c),
    body: DecoratedBox(
      decoration: const BoxDecoration(
        gradient: RadialGradient(
          center: Alignment(0, -.28),
          radius: .85,
          colors: [Color(0xff22243a), Color(0xff10111c), Color(0xff0b0c13)],
        ),
      ),
      child: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: LayoutBuilder(
              builder: (context, bounds) {
                final size = _WelcomeSizes(bounds.maxHeight);
                // The artwork takes the height the copy and buttons leave,
                // so both stay on screen; only very short screens scroll.
                return SingleChildScrollView(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(minHeight: bounds.maxHeight),
                    child: IntrinsicHeight(
                      child: Column(
                        children: [
                          _topBar(context),
                          SizedBox(height: size.gap),
                          Expanded(
                            child: FlexibleIntrinsicHeight(
                              height: size.minArtwork,
                              child: Center(
                                child: ConstrainedBox(
                                  constraints: const BoxConstraints(
                                    maxHeight: 420,
                                  ),
                                  child: _artwork(context),
                                ),
                              ),
                            ),
                          ),
                          _copy(context, size),
                          _actions(context, size),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ),
    ),
  );

  Widget _topBar(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(22, 8, 22, 0),
    child: Row(
      children: [
        const WelcomeLogo(),
        const Spacer(),
        TextButton(
          onPressed: () => TmsRoute.signIn.open(context),
          child: Text(
            context.tr('common.sign_in'),
            style: const TextStyle(
              color: Color(0xffc9cbe0),
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    ),
  );

  double get _ms => (_orbit.lastElapsedDuration?.inMicroseconds ?? 0) / 1000;

  Widget _artwork(BuildContext context) => AnimatedBuilder(
    animation: Listenable.merge([_orbit, _wave]),
    builder: (context, child) {
      final reduced = MediaQuery.disableAnimationsOf(context);
      return WelcomeOrbitArtwork(
        ms: _ms,
        reduced: reduced,
        wave: _wave.value,
        core: Semantics(
          button: true,
          label: context.tr('welcome.sabi_pipu'),
          child: GestureDetector(
            onTap: () {
              if (!reduced) _wave.forward(from: 0);
            },
            child: WelcomeMark(ms: reduced ? 2000 : _ms),
          ),
        ),
      );
    },
  );

  Widget _copy(BuildContext context, _WelcomeSizes size) {
    final headline = TextStyle(
      color: const Color(0xfff3f5fe),
      fontWeight: FontWeight.w800,
      fontSize: size.headline,
      letterSpacing: -1.2 * size.headline / 34,
      height: 1.08,
    );
    final phrase = headline.copyWith(
      color: Colors.white,
      letterSpacing: -1.1 * size.headline / 34,
    );
    return SlideUpEntrance(
      start: .25,
      end: .80,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 28),
        child: Column(
          children: [
            Text(
              context.tr('welcome.your_teams_rhythm'),
              textAlign: TextAlign.center,
              style: headline,
            ),
            // Every phrase is laid out unseen, so the copy keeps the height
            // of the longest one and the artwork doesn't jump as they turn.
            Stack(
              alignment: Alignment.topCenter,
              children: [
                for (final key in _phrases)
                  ExcludeSemantics(
                    child: Opacity(
                      opacity: 0,
                      child: Text(
                        context.tr(key),
                        textAlign: TextAlign.center,
                        style: phrase,
                      ),
                    ),
                  ),
                ClipRect(
                  child: AnimatedSwitcher(
                    duration: DesignMotion.duration(
                      context,
                      DesignMotion.object,
                    ),
                    transitionBuilder: (child, animation) => FadeTransition(
                      opacity: animation,
                      child: SlideTransition(
                        position:
                            Tween(
                              begin: const Offset(0, 1),
                              end: Offset.zero,
                            ).animate(
                              CurvedAnimation(
                                parent: animation,
                                curve: DesignMotion.curve,
                              ),
                            ),
                        child: child,
                      ),
                    ),
                    child: ShaderMask(
                      key: ValueKey(_index),
                      shaderCallback: (bounds) => const LinearGradient(
                        colors: [Color(0xffb3a8f2), Color(0xff5fd3c4)],
                      ).createShader(bounds),
                      child: Text(
                        context.tr(_phrases[_index]),
                        textAlign: TextAlign.center,
                        style: phrase,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            SizedBox(height: size.gap * 2),
            Text(
              context.tr(
                'welcome.assign_review_and_celebrate_work_tasks_approvals',
              ),
              textAlign: TextAlign.center,
              style: TextStyle(
                color: const Color(0xffa4a7bd),
                fontSize: size.body,
                fontWeight: FontWeight.w500,
                height: 1.4,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _actions(BuildContext context, _WelcomeSizes size) => SlideUpEntrance(
    start: .35,
    end: 1.0,
    child: Padding(
      padding: EdgeInsets.fromLTRB(36, size.gap * 3, 36, size.gap * 2),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(40),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xff9184d9).withValues(alpha: .35),
                  blurRadius: 30,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xfff3f5fe),
                foregroundColor: const Color(0xff161826),
                minimumSize: Size.fromHeight(size.button),
                shape: const StadiumBorder(),
              ),
              onPressed: () => TmsRoute.setup.open(context),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    context.tr('welcome.get_started'),
                    style: TextStyle(
                      fontSize: size.buttonText,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(width: 10),
                  const Icon(TmsIcons.arrowForward, size: 20),
                ],
              ),
            ),
          ),
          const SizedBox(height: 4),
          TextButton(
            onPressed: () => TmsRoute.signIn.open(context),
            child: Text(
              context.tr('welcome.i_already_have_an_account'),
              style: const TextStyle(
                color: Color(0xffa4a7bd),
                fontWeight: FontWeight.w600,
                fontSize: 14.5,
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

/// Type, button and spacing sizes for the height the welcome screen has:
/// the full design from about 840 points, and a tighter version down to 640
/// so the copy and both buttons fit without scrolling.
class _WelcomeSizes {
  _WelcomeSizes(double height)
    : _t = ((height - 640) / (840 - 640)).clamp(0.0, 1.0);

  final double _t;
  double _fit(double small, double full) => small + (full - small) * _t;

  double get headline => _fit(28, 34);
  double get body => _fit(14, 15.5);
  double get button => _fit(54, 64);
  double get buttonText => _fit(16.5, 18);
  double get gap => _fit(4, 6);

  /// The least the artwork shrinks to before the screen scrolls instead.
  double get minArtwork => _fit(170, 240);
}
