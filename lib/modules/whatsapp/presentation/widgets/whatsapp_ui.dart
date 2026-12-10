import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/services/browser_service.dart';
import '../../../../l10n/network_failure_localization.dart';
import '../../../../shared/design/design_widgets.dart';
import '../../../authentication/domain/account.dart';
import '../../application/whatsapp_controller.dart';
import '../../domain/whatsapp_link.dart';

/// The copy for a field issue on the linking steps.
String whatsAppIssueText(BuildContext context, WhatsAppIssue issue) =>
    context.tr(switch (issue) {
      WhatsAppIssue.invalidPhone => 'whatsapp.errors.invalid_phone',
      WhatsAppIssue.codeFormat => 'whatsapp.errors.code_format',
      WhatsAppIssue.wrongCode => 'whatsapp.errors.wrong_code',
      WhatsAppIssue.noCode => 'whatsapp.errors.no_code',
      WhatsAppIssue.tooMany => 'whatsapp.errors.too_many',
      WhatsAppIssue.taken => 'whatsapp.errors.taken',
    });

/// A failed request as a toast.
void whatsAppErrorToast(BuildContext context, Object error) {
  if (!context.mounted) return;
  designToast(context, switch (error) {
    AccountFailure(:final type) => type.localizedMessage(context),
    WhatsAppFailure(reason: WhatsAppLinkError.taken) => context.tr(
      'whatsapp.errors.taken',
    ),
    _ => context.tr('network.errors.unknown'),
  });
}

/// Opens a chat with the bot with [text] typed in. WhatsApp opens the
/// link when it's installed, and the browser otherwise. Returns whether
/// anything opened.
Future<bool> openWhatsAppBot(BuildContext context, String text) async {
  final chat = whatsAppBotChat(text);
  if (chat == null) return false;
  final opened = await BrowserService.open(chat).catchError((_) => false);
  if (!opened && context.mounted) {
    designToast(
      context,
      context.tr(
        'whatsapp.steps.send.open_failed',
        namedArgs: {'phone': prettyWhatsAppPhone(whatsAppBotPhone ?? '')},
      ),
    );
  }
  return opened;
}
