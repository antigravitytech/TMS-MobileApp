import 'package:easy_localization/easy_localization.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../router/tms_routes.dart';
import '../../../../shared/design/design_tokens.dart';
import '../../../../shared/design/design_widgets.dart';
import '../../../../shared/design/tms_icons.dart';
import '../../../../shared/widgets/tms_button.dart';
import '../../../../shared/widgets/tms_confirm_dialog.dart';
import '../../../settings/presentation/widgets/settings_ui.dart';
import '../../application/whatsapp_controller.dart';
import '../../domain/whatsapp_link.dart';
import 'whatsapp_ui.dart';

/// A linked number: open the chat, WhatsApp alerts on or off, which alerts
/// go there, and unlinking.
class WhatsAppLinked extends ConsumerStatefulWidget {
  const WhatsAppLinked({super.key, required this.link});
  final WhatsAppLink link;
  @override
  ConsumerState<WhatsAppLinked> createState() => _WhatsAppLinkedState();
}

class _WhatsAppLinkedState extends ConsumerState<WhatsAppLinked> {
  bool unlinking = false;

  WhatsAppLinkNotifier get _notifier => ref.read(whatsAppLinkProvider.notifier);

  Future<void> _alerts(bool on) async {
    try {
      await _notifier.setAlerts(on);
      if (mounted) {
        designToast(
          context,
          context.tr(
            on ? 'whatsapp.linked.alerts_on' : 'whatsapp.linked.alerts_off',
          ),
        );
      }
    } catch (error) {
      if (mounted) whatsAppErrorToast(context, error);
    }
  }

  Future<void> _unlink(String phone) async {
    final ok = await showTmsConfirmDialog(
      context,
      title: context.tr(
        'whatsapp.linked.unlink_title',
        namedArgs: {'phone': phone},
      ),
      message: context.tr('whatsapp.linked.unlink_body'),
      confirmLabel: context.tr('whatsapp.linked.unlink'),
      icon: TmsIcons.unlink,
      destructive: true,
    );
    if (!ok || !mounted) return;
    setState(() => unlinking = true);
    try {
      await _notifier.unlink();
      if (mounted) designToast(context, context.tr('whatsapp.linked.unlinked'));
    } catch (error) {
      if (mounted) whatsAppErrorToast(context, error);
    } finally {
      if (mounted) setState(() => unlinking = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final link = widget.link;
    final phone = prettyWhatsAppPhone(link.phone);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: DesignSpace.item,
      children: [
        DesignCard(
          padding: const EdgeInsets.all(18),
          child: Row(
            spacing: 14,
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: DesignColor.green.withValues(alpha: .16),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(
                  TmsIcons.checkDouble,
                  color: DesignColor.green,
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 2,
                  children: [
                    Text(
                      context.tr(
                        'whatsapp.linked.title',
                        namedArgs: {'phone': phone},
                      ),
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (link.linkedAt case final at?)
                      DesignLabel(
                        context.tr(
                          'whatsapp.linked.since',
                          namedArgs: {
                            'date': DateFormat.yMMMd(
                              context.locale.toString(),
                            ).format(at),
                          },
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
        SettingsGroup(
          children: [
            SettingsRow(
              title: context.tr('whatsapp.linked.alerts'),
              detail: context.tr('whatsapp.linked.alerts_hint'),
              trailing: SettingsToggle(
                label: context.tr('whatsapp.linked.alerts'),
                value: link.alerts,
                onChanged: _alerts,
              ),
            ),
            SettingsRow(
              title: context.tr('whatsapp.linked.choose'),
              leading: const SettingsIcon(
                TmsIcons.notifications,
                DesignColor.amber,
              ),
              onTap: () => TmsRoute.notificationSettings.open(context),
            ),
          ],
        ),
        if (whatsAppBotChat('HELP') != null)
          TmsButton(
            label: context.tr('whatsapp.linked.open'),
            trailingIcon: TmsIcons.openExternal,
            onPressed: () => openWhatsAppBot(context, 'HELP'),
          ),
        TextButton.icon(
          style: TextButton.styleFrom(foregroundColor: DesignColor.red),
          onPressed: unlinking ? null : () => _unlink(phone),
          icon: const Icon(TmsIcons.unlink, size: 18),
          label: Text(context.tr('whatsapp.linked.unlink')),
        ),
      ],
    );
  }
}
