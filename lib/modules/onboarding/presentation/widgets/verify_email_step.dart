import 'package:easy_localization/easy_localization.dart';
import '../../../../shared/widgets/tms_button.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../../../../shared/animation/slide_up_entrance.dart';
import '../../../../shared/design/design_tokens.dart';
import '../../../../shared/design/tms_icons.dart';
import 'profile_avatar_picker.dart';

/// "Verify your email", after About you: the code sent to [email], typed
/// here or confirmed by the link in the email.
class VerifyEmailStep extends StatelessWidget {
  const VerifyEmailStep({
    super.key,
    required this.email,
    required this.code,
    required this.busy,
    required this.canVerify,
    required this.onCode,
    required this.onVerify,
    required this.onResend,
    required this.onWrongEmail,
  });

  final String email, code;
  final bool busy, canVerify;
  final ValueChanged<String> onCode;
  final VoidCallback onVerify, onResend, onWrongEmail;

  @override
  Widget build(BuildContext context) {
    final tr = context.tr;
    final muted = context.profileSetupMuted;
    final link = TextButton.styleFrom(
      foregroundColor: context.lavender,
      padding: EdgeInsets.zero,
      minimumSize: const Size(0, 36),
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      textStyle: Theme.of(context).textTheme.labelLarge?.copyWith(
        fontSize: 14.5,
        fontWeight: FontWeight.w500,
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: SlideUpEntrance.staggered([
        Align(
          alignment: Alignment.centerLeft,
          child: Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              color: DesignColor.purple.withValues(alpha: .12),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: DesignColor.purple.withValues(alpha: .7),
              ),
              boxShadow: [
                BoxShadow(
                  color: DesignColor.purple.withValues(alpha: .35),
                  blurRadius: 18,
                ),
              ],
            ),
            child: Icon(TmsIcons.email, size: 28, color: context.foreground),
          ),
        ),
        const SizedBox(height: 22),
        Text(
          tr('onboarding.verify.title'),
          style: const TextStyle(
            fontSize: 28,
            fontWeight: FontWeight.w700,
            height: 1.12,
            letterSpacing: -.7,
          ),
        ),
        const SizedBox(height: 10),
        Text.rich(
          TextSpan(
            style: TextStyle(color: muted, fontSize: 15, height: 1.45),
            children: [
              TextSpan(text: tr('onboarding.verify.sent_before')),
              TextSpan(
                text: email,
                style: TextStyle(color: context.foreground),
              ),
              TextSpan(text: tr('onboarding.verify.sent_after')),
            ],
          ),
        ),
        const SizedBox(height: 26),
        Text(
          tr('onboarding.verify.code'),
          style: TextStyle(
            color: muted,
            fontSize: 13,
            fontWeight: FontWeight.w500,
            height: 1.45,
          ),
        ),
        const SizedBox(height: 8),
        TextFormField(
          initialValue: code,
          onChanged: onCode,
          autofocus: true,
          keyboardType: TextInputType.number,
          textAlign: TextAlign.center,
          maxLength: 6,
          autofillHints: const [AutofillHints.oneTimeCode],
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          onFieldSubmitted: (_) => canVerify ? onVerify() : null,
          style: TextStyle(
            fontSize: 24,
            letterSpacing: 12,
            color: context.foreground,
          ),
          decoration: InputDecoration(
            counterText: '',
            hintText: '000000',
            hintStyle: TextStyle(color: context.profileSetupDim),
            filled: true,
            fillColor: context.panel,
            contentPadding: const EdgeInsets.symmetric(vertical: 16),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(15),
              borderSide: BorderSide(color: context.outline),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(15),
              borderSide: const BorderSide(color: DesignColor.purple),
            ),
          ),
        ),
        const SizedBox(height: 20),
        TmsButton(
          outlined: true,
          label: tr('onboarding.verify.submit'),
          busy: busy,
          onPressed: canVerify ? onVerify : null,
        ),
        const SizedBox(height: 10),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            TextButton(
              style: link,
              onPressed: busy ? null : onResend,
              child: Text(tr('onboarding.verify.resend')),
            ),
            TextButton(
              style: link.copyWith(
                foregroundColor: WidgetStatePropertyAll(muted),
              ),
              onPressed: busy ? null : onWrongEmail,
              child: Text(tr('onboarding.verify.wrong_email')),
            ),
          ],
        ),
      ]),
    );
  }
}
