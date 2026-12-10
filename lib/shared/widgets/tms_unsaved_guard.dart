import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';

import '../design/tms_icons.dart';
import 'tms_confirm_dialog.dart';

/// Asks before leaving a form with unsaved edits.
class UnsavedChangesGuard extends StatelessWidget {
  const UnsavedChangesGuard({
    super.key,
    required this.dirty,
    required this.child,
    this.titleKey = 'settings.discard.title',
    this.messageKey = 'settings.discard.body',
  });
  final bool dirty;
  final Widget child;

  /// Catalog keys for the dialog, for forms that aren't edits.
  final String titleKey, messageKey;

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !dirty,
    onPopInvokedWithResult: (didPop, _) async {
      if (didPop) return;
      final navigator = Navigator.of(context);
      final leave = await showTmsConfirmDialog(
        context,
        title: context.tr(titleKey),
        message: context.tr(messageKey),
        confirmLabel: context.tr('settings.discard.confirm'),
        icon: TmsIcons.edit,
        destructive: true,
      );
      if (leave) navigator.pop();
    },
    child: child,
  );
}
