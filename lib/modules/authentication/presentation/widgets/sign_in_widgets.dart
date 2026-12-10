import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../shared/animation/slide_up_entrance.dart';

import '../../../../shared/design/design_tokens.dart';
import '../../../../shared/design/tms_icons.dart';
import '../../../../shared/design/setup_controls.dart';
import '../../../../shared/design/hero_gradient.dart';

/// The hero header shared by sign-in and the password pages: the wordmark,
/// a title and a short line under it. [onBack] adds a back button.
class SignInHeader extends StatelessWidget {
  const SignInHeader({super.key, this.title, this.subtitle, this.onBack});

  /// Defaults to the sign-in welcome copy.
  final String? title, subtitle;
  final VoidCallback? onBack;
  @override
  Widget build(BuildContext context) {
    const wordmark = TextStyle(
      color: Color(0xfff3f5fe),
      fontSize: 20,
      fontWeight: FontWeight.w800,
      letterSpacing: -.6,
    );
    return CustomPaint(
      painter: const DesignHeroGradient(),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 16, 24, 30),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                if (onBack != null)
                  Padding(
                    padding: const EdgeInsetsDirectional.only(end: 6),
                    child: IconButton(
                      tooltip: MaterialLocalizations.of(
                        context,
                      ).backButtonTooltip,
                      onPressed: onBack,
                      color: const Color(0xfff3f5fe),
                      style: IconButton.styleFrom(
                        backgroundColor: const Color(0x1ff3f5fe),
                      ),
                      icon: const Icon(TmsIcons.chevronBack, size: 20),
                    ),
                  ),
                Semantics(
                  label: context.tr('onboarding.sabi_pipu'),
                  excludeSemantics: true,
                  child: Row(
                    spacing: 4,
                    children: [
                      Text(context.tr('sign_in.brand_start'), style: wordmark),
                      const Icon(
                        TmsIcons.check,
                        size: 22,
                        color: Color(0xff2bb3a3),
                      ),
                      Text(context.tr('sign_in.brand_end'), style: wordmark),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 26),
            SlideUpEntrance.ordered(
              order: 0,
              child: Text(
                title ?? context.tr('onboarding.welcome_back'),
                style: const TextStyle(
                  color: Color(0xfff3f5fe),
                  fontSize: 28,
                  fontWeight: FontWeight.w700,
                  height: 1.12,
                  letterSpacing: -.7,
                ),
              ),
            ),
            const SizedBox(height: 6),
            SlideUpEntrance.ordered(
              order: 1,
              child: Text(
                subtitle ??
                    context.tr('onboarding.one_sign_in_for_everyone_well_open'),
                style: const TextStyle(
                  color: Color(0xffc9cbe0),
                  fontSize: 15,
                  height: 1.45,
                  letterSpacing: 0,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class ProviderSignInButton extends StatelessWidget {
  const ProviderSignInButton({
    super.key,
    required this.onPressed,
    required this.microsoft,
  });
  final VoidCallback? onPressed;
  final bool microsoft;
  @override
  Widget build(BuildContext context) => OutlinedButton(
    onPressed: onPressed,
    style: OutlinedButton.styleFrom(
      foregroundColor: context.foreground,
      side: BorderSide(color: context.outline),
      minimumSize: const Size(0, 52),
      padding: const EdgeInsets.symmetric(horizontal: 6),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
      textStyle: Theme.of(context).textTheme.labelLarge?.copyWith(
        fontSize: 15,
        fontWeight: FontWeight.w700,
        letterSpacing: 0,
      ),
    ),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.center,
      spacing: 8,
      children: [
        ExcludeSemantics(
          child: microsoft
              ? const SizedBox.square(
                  dimension: 16,
                  child: Column(
                    spacing: 2,
                    children: [
                      Row(
                        spacing: 2,
                        children: [
                          _MicrosoftSquare(Color(0xfff25022)),
                          _MicrosoftSquare(Color(0xff7fba00)),
                        ],
                      ),
                      Row(
                        spacing: 2,
                        children: [
                          _MicrosoftSquare(Color(0xff00a4ef)),
                          _MicrosoftSquare(Color(0xffffb900)),
                        ],
                      ),
                    ],
                  ),
                )
              : const Text(
                  'G',
                  style: TextStyle(
                    color: Color(0xff8ab4f8),
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                  ),
                ),
        ),
        Flexible(
          child: Text(
            context.tr(
              microsoft ? 'onboarding.microsoft' : 'onboarding.google',
            ),
            textAlign: TextAlign.center,
          ),
        ),
      ],
    ),
  );
}

class _MicrosoftSquare extends StatelessWidget {
  const _MicrosoftSquare(this.color);
  final Color color;
  @override
  Widget build(BuildContext context) =>
      SizedBox.square(dimension: 7, child: ColoredBox(color: color));
}

class SignInDemoCard extends StatelessWidget {
  const SignInDemoCard({
    super.key,
    required this.label,
    required this.icon,
    required this.color,
    required this.onTap,
  });
  final String label;
  final IconData icon;
  final Color color;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => SizedBox(
    width: 92,
    child: Material(
      color: context.panel,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: context.outline),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 12),
          child: Column(
            spacing: 8,
            children: [
              SetupIconTile(icon, color),
              Text(
                label,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0,
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
