import 'package:auto_route/auto_route.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../router/tms_routes.dart';
import '../../../../shared/animation/slide_up_entrance.dart';
import '../../../../shared/design/design_tokens.dart';
import '../../../../shared/design/design_widgets.dart';
import '../../application/password_reset_notifier.dart';
import 'account_action_form.dart';
import 'sign_in_widgets.dart';

/// The sign-in layout for the forgot and reset password pages: the hero
/// header with a back button, then the page's form rising in below it.
class PasswordPage extends StatelessWidget {
  const PasswordPage({
    super.key,
    required this.title,
    required this.subtitle,
    required this.children,
  });
  final String title, subtitle;
  final List<Widget> children;

  /// Goes back to the previous page, or to sign-in when the page was opened
  /// from an email link.
  static void leave(BuildContext context) {
    final router = context.router;
    if (router.canPop()) {
      router.maybePop();
    } else {
      TmsRoute.signIn.reset(context);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: context.background,
    body: SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: ListView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: const EdgeInsets.only(bottom: 24),
            children: [
              SignInHeader(
                title: title,
                subtitle: subtitle,
                onBack: () => leave(context),
              ),
              const SizedBox(height: 22),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 16,
                  children: [
                    for (final (index, child) in children.indexed)
                      SlideUpEntrance.ordered(order: index + 2, child: child),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// A centred text link in the sign-in lavender.
class PasswordLink extends StatelessWidget {
  const PasswordLink({super.key, required this.label, required this.onPressed});
  final String label;
  final VoidCallback? onPressed;
  @override
  Widget build(BuildContext context) => Center(
    child: TextButton(
      style: TextButton.styleFrom(
        foregroundColor: context.lavender,
        textStyle: Theme.of(
          context,
        ).textTheme.labelLarge?.copyWith(fontSize: 13.5, letterSpacing: 0),
      ),
      onPressed: onPressed,
      child: Text(label),
    ),
  );
}

/// Shows a backend failure from [notifier] as a toast.
void showPasswordFailure(BuildContext context, PasswordResetNotifier notifier) {
  final failure = notifier.failure;
  designToast(
    context,
    failure == null
        ? context.tr('network.errors.unknown')
        : accountErrorMessage(context, failure),
  );
}
