import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';

import '../design/design_tokens.dart';

/// Asks the user to confirm an action in the app's dialog style: a tinted
/// icon tile, a title, a short message, then Cancel and the action side by
/// side. [destructive] colours the icon and action red.
///
/// Returns true only when the user confirms.
Future<bool> showTmsConfirmDialog(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
  required IconData icon,
  bool destructive = false,
}) async {
  final confirmed = await showGeneralDialog<bool>(
    context: context,
    barrierDismissible: true,
    barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
    barrierColor: const Color(0xa6000000),
    transitionDuration: DesignMotion.duration(
      context,
      const Duration(milliseconds: 220),
    ),
    pageBuilder: (dialogContext, _, _) => _TmsConfirmDialog(
      title: title,
      message: message,
      confirmLabel: confirmLabel,
      icon: icon,
      destructive: destructive,
    ),
    transitionBuilder: (_, animation, _, child) {
      final curved = CurvedAnimation(
        parent: animation,
        curve: DesignMotion.curve,
      );
      return FadeTransition(
        opacity: curved,
        child: ScaleTransition(
          scale: Tween(begin: .94, end: 1.0).animate(curved),
          child: child,
        ),
      );
    },
  );
  return confirmed ?? false;
}

class _TmsConfirmDialog extends StatelessWidget {
  const _TmsConfirmDialog({
    required this.title,
    required this.message,
    required this.confirmLabel,
    required this.icon,
    required this.destructive,
  });
  final String title, message, confirmLabel;
  final IconData icon;
  final bool destructive;

  @override
  Widget build(BuildContext context) {
    final accent = destructive ? DesignColor.red : DesignColor.purple;
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(15),
    );
    const buttonSize = Size(0, 50);
    final label = Theme.of(
      context,
    ).textTheme.labelLarge?.copyWith(fontSize: 15, fontWeight: FontWeight.w700);
    return SafeArea(
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 380),
            child: Material(
              color: context.panel,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(26),
                side: BorderSide(color: context.outline),
              ),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(22, 26, 22, 20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 60,
                      height: 60,
                      decoration: BoxDecoration(
                        color: accent.withValues(alpha: .14),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: accent.withValues(alpha: .35),
                        ),
                      ),
                      child: Icon(icon, color: accent, size: 28),
                    ),
                    const SizedBox(height: 18),
                    Text(
                      title,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -.4,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      message,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: context.muted,
                        fontSize: 14.5,
                        height: 1.45,
                      ),
                    ),
                    const SizedBox(height: 24),
                    Row(
                      spacing: 10,
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            style: OutlinedButton.styleFrom(
                              minimumSize: buttonSize,
                              foregroundColor: context.foreground,
                              side: BorderSide(color: context.outline),
                              shape: shape,
                              textStyle: label,
                            ),
                            onPressed: () => Navigator.of(context).pop(false),
                            child: Text(context.tr('common.cancel')),
                          ),
                        ),
                        Expanded(
                          child: FilledButton(
                            style: FilledButton.styleFrom(
                              minimumSize: buttonSize,
                              backgroundColor: accent,
                              foregroundColor: DesignColor.ink,
                              shape: shape,
                              textStyle: label,
                            ),
                            onPressed: () => Navigator.of(context).pop(true),
                            child: Text(confirmLabel),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
