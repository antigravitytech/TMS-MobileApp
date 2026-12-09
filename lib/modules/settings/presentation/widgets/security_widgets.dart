import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../shared/design/design_tokens.dart';
import '../../../../shared/design/design_widgets.dart';
import '../../../../shared/design/tms_icons.dart';
import '../../application/security_settings_controller.dart';
import 'settings_ui.dart';

/// A titled card holding one Password & email form.
class SecurityCard extends StatelessWidget {
  const SecurityCard({
    super.key,
    required this.icon,
    required this.title,
    required this.note,
    required this.children,
  });
  final IconData icon;
  final String title, note;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => DesignCard(
    padding: const EdgeInsets.all(18),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: DesignSpace.field,
      children: [
        Row(
          spacing: 12,
          children: [
            SettingsIcon(icon, context.lavender, size: 40),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 2,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  DesignLabel(note),
                ],
              ),
            ),
          ],
        ),
        ...children,
      ],
    ),
  );
}

/// Four bars that fill and change colour as a new password gets stronger.
class StrengthMeter extends StatelessWidget {
  const StrengthMeter(this.strength, {super.key});
  final PasswordStrength strength;

  @override
  Widget build(BuildContext context) {
    final level = strength.index;
    final color = switch (strength) {
      PasswordStrength.none => context.outline,
      PasswordStrength.weak => DesignColor.red,
      PasswordStrength.fair => DesignColor.amber,
      PasswordStrength.good => DesignColor.teal,
      PasswordStrength.strong => DesignColor.green,
    };
    final duration = DesignMotion.duration(context, DesignMotion.fast);
    return Semantics(
      liveRegion: true,
      label: strength == PasswordStrength.none
          ? null
          : context.tr('settings.security.strength.${strength.name}'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 6,
        children: [
          Row(
            spacing: 5,
            children: [
              for (var i = 1; i <= 4; i++)
                Expanded(
                  child: AnimatedContainer(
                    duration: duration,
                    curve: DesignMotion.curve,
                    height: 4,
                    decoration: BoxDecoration(
                      color: i <= level
                          ? color
                          : context.outline.withValues(alpha: .6),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
            ],
          ),
          ExcludeSemantics(
            child: AnimatedSwitcher(
              duration: duration,
              child: Text(
                strength == PasswordStrength.none
                    ? context.tr('settings.security.strength_hint')
                    : context.tr('settings.security.strength.${strength.name}'),
                key: ValueKey(strength),
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: strength == PasswordStrength.none
                      ? FontWeight.w400
                      : FontWeight.w600,
                  color: strength == PasswordStrength.none
                      ? context.muted
                      : color,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Confirms where a sign-in email link went.
class SentBanner extends StatelessWidget {
  const SentBanner({
    super.key,
    required this.message,
    required this.onDismiss,
    this.action,
    this.onAction,
  });
  final String message;
  final String? action;
  final VoidCallback? onAction;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsetsDirectional.fromSTEB(14, 12, 6, 12),
    decoration: BoxDecoration(
      color: DesignColor.green.withValues(alpha: .1),
      border: Border.all(color: DesignColor.green.withValues(alpha: .3)),
      borderRadius: BorderRadius.circular(15),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 10,
      children: [
        const Padding(
          padding: EdgeInsets.only(top: 1),
          child: Icon(TmsIcons.email, size: 18, color: DesignColor.green),
        ),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 4,
            children: [
              Text(
                message,
                style: const TextStyle(fontSize: 13.5, height: 1.4),
              ),
              if (action case final label?)
                GestureDetector(
                  onTap: onAction,
                  child: Text(
                    label,
                    style: TextStyle(
                      color: context.lavender,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
            ],
          ),
        ),
        IconButton(
          onPressed: onDismiss,
          tooltip: context.tr('settings.security.dismiss'),
          visualDensity: VisualDensity.compact,
          icon: Icon(TmsIcons.close, size: 16, color: context.muted),
        ),
      ],
    ),
  );
}
