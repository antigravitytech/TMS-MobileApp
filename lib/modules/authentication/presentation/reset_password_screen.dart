import 'package:auto_route/auto_route.dart';
import 'package:easy_localization/easy_localization.dart';
import '../../../shared/widgets/tms_button.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../router/tms_routes.dart';
import '../../../shared/design/design_widgets.dart';
import '../../../shared/widgets/tms_text_field.dart';
import '../application/password_reset_notifier.dart';
import 'widgets/password_page.dart';

/// Sets a new password. Opened from the emailed link it already carries the
/// token; opened from the app it asks for the code from that email.
class ResetPasswordScreen extends ConsumerStatefulWidget {
  const ResetPasswordScreen({super.key});
  @override
  ConsumerState<ResetPasswordScreen> createState() =>
      _ResetPasswordScreenState();
}

class _ResetPasswordScreenState extends ConsumerState<ResetPasswordScreen> {
  late final _linkToken = context.routeData.queryParams.getString('token', '');
  final _token = TextEditingController();
  final _password = TextEditingController();
  final _confirmation = TextEditingController();
  PasswordResetResult? _problem;

  @override
  void dispose() {
    _token.dispose();
    _password.dispose();
    _confirmation.dispose();
    super.dispose();
  }

  Future<void> _reset() async {
    setState(() => _problem = null);
    final notifier = ref.read(passwordResetProvider.notifier);
    final result = await notifier.reset(
      token: _linkToken.isEmpty ? _token.text : _linkToken,
      password: _password.text,
      confirmation: _confirmation.text,
    );
    if (!mounted) return;
    switch (result) {
      case PasswordResetResult.reset:
        TextInput.finishAutofillContext();
        designToast(
          context,
          context.tr('authentication.password_reset_complete'),
        );
        TmsRoute.signIn.reset(context);
      case PasswordResetResult.failed:
        showPasswordFailure(context, notifier);
      case PasswordResetResult.ignored:
        break;
      default:
        setState(() => _problem = result);
    }
  }

  String? _error(PasswordResetResult problem, String key) =>
      _problem == problem ? context.tr(key) : null;

  @override
  Widget build(BuildContext context) {
    final busy = ref.watch(passwordResetProvider);
    return PasswordPage(
      title: context.tr('password_reset.reset_title'),
      subtitle: context.tr(
        _linkToken.isEmpty
            ? 'password_reset.reset_subtitle_code'
            : 'password_reset.reset_subtitle',
      ),
      children: [
        AutofillGroup(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 16,
            children: [
              if (_linkToken.isEmpty)
                TmsTextField(
                  label: context.tr('password_reset.code'),
                  hint: context.tr('password_reset.code_hint'),
                  controller: _token,
                  enabled: !busy,
                  errorText: _error(
                    PasswordResetResult.missingToken,
                    'password_reset.code_required',
                  ),
                ),
              TmsTextField(
                label: context.tr('password_reset.new_password'),
                hint: context.tr('onboarding.password_hint'),
                controller: _password,
                password: true,
                enabled: !busy,
                autofillHints: const [AutofillHints.newPassword],
                errorText: _error(
                  PasswordResetResult.weakPassword,
                  'password_reset.password_length',
                ),
              ),
              TmsTextField(
                label: context.tr('password_reset.confirm_password'),
                controller: _confirmation,
                password: true,
                enabled: !busy,
                autofillHints: const [AutofillHints.newPassword],
                errorText: _error(
                  PasswordResetResult.mismatch,
                  'password_reset.mismatch',
                ),
                onSubmitted: (_) => _reset(),
              ),
            ],
          ),
        ),
        TmsButton(
          label: context.tr('password_reset.save'),
          busyLabel: context.tr('password_reset.saving'),
          busy: busy,
          onPressed: _reset,
        ),
        PasswordLink(
          label: context.tr('password_reset.back_to_sign_in'),
          onPressed: busy ? null : () => TmsRoute.signIn.reset(context),
        ),
      ],
    );
  }
}
