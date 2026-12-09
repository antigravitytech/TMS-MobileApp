import 'package:auto_route/auto_route.dart';
import 'package:easy_localization/easy_localization.dart';
import '../../../shared/widgets/tms_button.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../router/tms_routes.dart';
import '../../../shared/design/design_tokens.dart';
import '../../../shared/design/design_widgets.dart';
import '../../../shared/design/tms_icons.dart';
import '../../../shared/widgets/tms_text_field.dart';
import '../application/password_reset_notifier.dart';
import 'widgets/password_page.dart';

/// Asks for the sign-in email and sends a reset link, then explains where
/// the link went and how to use it.
class ForgotPasswordScreen extends ConsumerStatefulWidget {
  const ForgotPasswordScreen({super.key});
  @override
  ConsumerState<ForgotPasswordScreen> createState() =>
      _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends ConsumerState<ForgotPasswordScreen> {
  late final _email = TextEditingController(
    text: context.routeData.queryParams.getString('email', ''),
  );
  String? _sentTo, _error;

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    setState(() => _error = null);
    final notifier = ref.read(passwordResetProvider.notifier);
    final result = await notifier.requestLink(_email.text);
    if (!mounted) return;
    switch (result) {
      case PasswordResetResult.sent:
        final resend = _sentTo != null;
        setState(() => _sentTo = _email.text.trim());
        if (resend) {
          designToast(context, context.tr('password_reset.link_resent'));
        }
      case PasswordResetResult.invalidEmail:
        setState(() => _error = context.tr('password_reset.invalid_email'));
      case PasswordResetResult.failed:
        showPasswordFailure(context, notifier);
      default:
        break;
    }
  }

  void _enterCode() => context.router.pushPath(
    Uri(
      path: TmsRoute.resetPassword.path,
      queryParameters: {'email': ?_sentTo},
    ).toString(),
  );

  @override
  Widget build(BuildContext context) {
    final busy = ref.watch(passwordResetProvider);
    final sentTo = _sentTo;
    if (sentTo == null) {
      return PasswordPage(
        title: context.tr('password_reset.forgot_title'),
        subtitle: context.tr('password_reset.forgot_subtitle'),
        children: [
          AutofillGroup(
            child: TmsTextField(
              label: context.tr('onboarding.email'),
              controller: _email,
              enabled: !busy,
              keyboardType: TextInputType.emailAddress,
              autofillHints: const [AutofillHints.email],
              errorText: _error,
              onSubmitted: (_) => _send(),
            ),
          ),
          TmsButton(
            label: context.tr('password_reset.send_link'),
            busyLabel: context.tr('password_reset.sending'),
            busy: busy,
            onPressed: _send,
          ),
          PasswordLink(
            label: context.tr('password_reset.have_code'),
            onPressed: busy ? null : _enterCode,
          ),
        ],
      );
    }
    return PasswordPage(
      title: context.tr('password_reset.sent_title'),
      subtitle: context.tr(
        'password_reset.sent_subtitle',
        namedArgs: {'email': sentTo},
      ),
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: context.panel,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: context.outline),
          ),
          child: Row(
            spacing: 14,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(TmsIcons.email, color: DesignColor.purple, size: 24),
              Expanded(
                child: Text(
                  context.tr('password_reset.sent_hint'),
                  style: TextStyle(
                    color: context.muted,
                    fontSize: 14,
                    height: 1.45,
                  ),
                ),
              ),
            ],
          ),
        ),
        TmsButton(
          label: context.tr('password_reset.enter_code'),
          onPressed: busy ? null : _enterCode,
        ),
        PasswordLink(
          label: context.tr('password_reset.resend'),
          onPressed: busy ? null : _send,
        ),
        PasswordLink(
          label: context.tr('password_reset.back_to_sign_in'),
          onPressed: () => PasswordPage.leave(context),
        ),
      ],
    );
  }
}
