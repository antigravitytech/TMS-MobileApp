import 'package:easy_localization/easy_localization.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../l10n/network_failure_localization.dart';
import '../../../shared/design/design_tokens.dart';
import '../../../shared/design/design_widgets.dart';
import '../../../shared/design/tms_icons.dart';
import '../../authentication/domain/account.dart';
import '../application/whatsapp_controller.dart';
import 'widgets/whatsapp_intro.dart';
import 'widgets/whatsapp_link_steps.dart';
import 'widgets/whatsapp_linked.dart';

/// Settings › WhatsApp: link a number to use the bot and get alerts there,
/// or manage the linked one.
class WhatsAppSettingsScreen extends ConsumerWidget {
  const WhatsAppSettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(whatsAppLinkProvider);
    final link = async.value;
    return DesignPage(
      title: context.tr('whatsapp.title'),
      gap: DesignSpace.section,
      children: [
        if (async.isLoading && !async.hasValue)
          const Padding(
            padding: EdgeInsets.all(48),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (async.hasError && !async.hasValue)
          Column(
            children: [
              DesignEmpty(
                context.tr('whatsapp.load_failed'),
                switch (async.error) {
                  AccountFailure(:final type) => type.localizedMessage(context),
                  _ => context.tr('network.errors.unknown'),
                },
                icon: TmsIcons.warning,
              ),
              DesignButton(
                context.tr('settings.retry'),
                secondary: true,
                icon: TmsIcons.repeat,
                onPressed: () => ref.invalidate(whatsAppLinkProvider),
              ),
            ],
          )
        else if (link != null)
          WhatsAppLinked(link: link)
        else ...[
          const WhatsAppHero(),
          const WhatsAppLinkSteps(),
        ],
        const WhatsAppCommands(),
      ],
    );
  }
}
