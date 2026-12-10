import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/environment.dart';
import '../../../router/tms_routes.dart';
import '../../../shared/design/design_tokens.dart';
import '../../../shared/design/design_widgets.dart';
import '../../../shared/design/tms_icons.dart';
import '../../../shared/widgets/tms_button.dart';
import '../../../shared/widgets/tms_text_field.dart';
import '../../authentication/application/account_session.dart';
import '../../authentication/domain/account.dart';
import '../../authentication/presentation/widgets/account_action_form.dart';
import '../application/security_settings_controller.dart';
import 'widgets/security_widgets.dart';

/// Settings › Password & email.
class SecuritySettingsScreen extends ConsumerStatefulWidget {
  const SecuritySettingsScreen({super.key});
  @override
  ConsumerState<SecuritySettingsScreen> createState() =>
      _SecuritySettingsScreenState();
}

class _SecuritySettingsScreenState
    extends ConsumerState<SecuritySettingsScreen> {
  final _current = TextEditingController();
  final _next = TextEditingController();
  final _email = TextEditingController();
  final _emailPassword = TextEditingController();
  SecurityResult? _passwordIssue, _emailIssue;

  @override
  void dispose() {
    for (final c in [_current, _next, _email, _emailPassword]) {
      c.dispose();
    }
    super.dispose();
  }

  SecuritySettings get _notifier => ref.read(securitySettingsProvider.notifier);

  String? _message(SecurityResult? issue, Set<SecurityResult> mine) =>
      issue == null || !mine.contains(issue)
      ? null
      : context.tr('settings.security.issue.${issue.name}');

  void _failed(Object error) {
    if (!mounted) return;
    designToast(
      context,
      error is AccountFailure
          ? accountErrorMessage(context, error)
          : context.tr('network.errors.unknown'),
    );
  }

  Future<void> _changePassword() async {
    FocusScope.of(context).unfocus();
    try {
      final result = await _notifier.changePassword(_current.text, _next.text);
      if (!mounted) return;
      setState(
        () => _passwordIssue = result == SecurityResult.done ? null : result,
      );
      if (result != SecurityResult.done) return;
      if (ref.read(environmentProvider).isLive) {
        designToast(context, context.tr('settings.security.password_updated'));
        TmsRoute.welcome.reset(context);
      } else {
        _current.clear();
        _next.clear();
        designToast(context, context.tr('settings.security.password_preview'));
      }
    } catch (error) {
      _failed(error);
    }
  }

  Future<void> _changeEmail(String currentEmail) async {
    FocusScope.of(context).unfocus();
    try {
      final result = await _notifier.requestEmailChange(
        _email.text,
        _emailPassword.text,
        currentEmail,
      );
      if (!mounted) return;
      setState(
        () => _emailIssue = result == SecurityResult.done ? null : result,
      );
      if (result == SecurityResult.done) {
        _email.clear();
        _emailPassword.clear();
      }
    } catch (error) {
      _failed(error);
    }
  }

  Future<void> _enterCode() async {
    final done = await showAccountAction(
      context,
      AccountAction.confirmEmailChange,
    );
    if (done == true && mounted) {
      _notifier.dismissSent();
      designToast(context, context.tr('settings.security.email_changed'));
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(securitySettingsProvider);
    final live = ref.watch(environmentProvider).isLive;
    final email = live
        ? ref.watch(accountSessionProvider)?.email ?? ''
        : 'chioma@acmegroup.com';
    const passwordIssues = {
      SecurityResult.tooShort,
      SecurityResult.tooLong,
      SecurityResult.sameAsCurrent,
    };
    return DesignPage(
      title: context.tr('settings.password_email'),
      subtitle: context.tr('settings.security.subtitle'),
      subtitleBelow: true,
      gap: DesignSpace.section,
      children: [
        SecurityCard(
          icon: TmsIcons.key,
          title: context.tr('settings.security.password'),
          note: context.tr('settings.security.signed_out'),
          children: [
            TmsTextField(
              label: context.tr('settings.security.current_password'),
              controller: _current,
              password: true,
              enabled: !state.passwordBusy,
              autofillHints: const [AutofillHints.password],
              errorText: _message(_passwordIssue, {SecurityResult.needCurrent}),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 10,
              children: [
                TmsTextField(
                  label: context.tr('settings.security.new_password'),
                  controller: _next,
                  password: true,
                  enabled: !state.passwordBusy,
                  autofillHints: const [AutofillHints.newPassword],
                  errorText: _message(_passwordIssue, passwordIssues),
                  onSubmitted: (_) => _changePassword(),
                ),
                ValueListenableBuilder(
                  valueListenable: _next,
                  builder: (context, value, _) =>
                      StrengthMeter(passwordStrength(value.text)),
                ),
              ],
            ),
            TmsButton(
              label: context.tr('settings.security.update_password'),
              outlined: true,
              busy: state.passwordBusy,
              onPressed: _changePassword,
            ),
          ],
        ),
        SecurityCard(
          icon: TmsIcons.email,
          title: context.tr('settings.security.email_title'),
          note: context.tr(
            'settings.security.currently',
            namedArgs: {'email': email},
          ),
          children: [
            if (state.sentTo case final sentTo?)
              SentBanner(
                message: context.tr(
                  'settings.security.check_link',
                  namedArgs: {'email': sentTo},
                ),
                action: live
                    ? context.tr('settings.security.enter_code')
                    : null,
                onAction: _enterCode,
                onDismiss: _notifier.dismissSent,
              ),
            TmsTextField(
              label: context.tr('settings.security.new_email'),
              controller: _email,
              enabled: !state.emailBusy,
              keyboardType: TextInputType.emailAddress,
              autofillHints: const [AutofillHints.email],
              errorText: _message(_emailIssue, {
                SecurityResult.invalidEmail,
                SecurityResult.sameEmail,
              }),
            ),
            TmsTextField(
              label: context.tr('settings.security.current_password'),
              controller: _emailPassword,
              password: true,
              enabled: !state.emailBusy,
              autofillHints: const [AutofillHints.password],
              errorText: _message(_emailIssue, {SecurityResult.needCurrent}),
              onSubmitted: (_) => _changeEmail(email),
            ),
            TmsButton(
              label: context.tr('settings.security.send_link'),
              outlined: true,
              busy: state.emailBusy,
              onPressed: () => _changeEmail(email),
            ),
          ],
        ),
        Row(
          spacing: 8,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(TmsIcons.shieldTick, size: 16, color: context.muted),
            Expanded(child: DesignLabel(context.tr('settings.security.tip'))),
          ],
        ),
      ],
    );
  }
}
