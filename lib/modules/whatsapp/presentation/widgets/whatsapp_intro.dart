import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../shared/design/design_tokens.dart';
import '../../../../shared/design/design_widgets.dart';
import '../../../../shared/design/tms_icons.dart';
import '../../../../shared/widgets/tms_chip.dart';
import '../../domain/whatsapp_link.dart';

/// What linking gives me: a short pitch, what the bot does, and an example
/// conversation with it.
class WhatsAppHero extends StatelessWidget {
  const WhatsAppHero({super.key});

  static const _chips = {
    'tasks': TmsIcons.list,
    'act': TmsIcons.play,
    'clock': TmsIcons.clock,
    'calendar': TmsIcons.calendar,
    'alerts': TmsIcons.notifications,
  };

  @override
  Widget build(BuildContext context) => DesignCard(
    padding: const EdgeInsets.all(18),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            color: DesignColor.green.withValues(alpha: .16),
            borderRadius: BorderRadius.circular(14),
          ),
          child: const Icon(TmsIcons.chat, color: DesignColor.green),
        ),
        const SizedBox(height: DesignSpace.item),
        Text(
          context.tr('whatsapp.hero.title'),
          style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 6),
        Text(
          context.tr('whatsapp.hero.body'),
          style: TextStyle(color: context.muted, fontSize: 14, height: 1.45),
        ),
        const SizedBox(height: DesignSpace.item),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final MapEntry(:key, :value) in _chips.entries)
              TmsChip(
                label: context.tr('whatsapp.hero.chips.$key'),
                icon: value,
                compact: true,
              ),
          ],
        ),
        const SizedBox(height: DesignSpace.field),
        const _ChatPreview(),
      ],
    ),
  );
}

/// A few lines with the bot, so people see what they're linking.
class _ChatPreview extends StatelessWidget {
  const _ChatPreview();

  @override
  Widget build(BuildContext context) {
    final lines = [
      for (var i = 1; i <= 3; i++) ...[
        (true, context.tr('whatsapp.chat.you$i')),
        (false, context.tr('whatsapp.chat.bot$i')),
      ],
    ];
    return ExcludeSemantics(
      child: Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: context.background,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: context.outline),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              color: context.raised,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              child: Row(
                spacing: 9,
                children: [
                  CircleAvatar(
                    radius: 14,
                    backgroundColor: DesignColor.purple.withValues(alpha: .2),
                    child: Icon(
                      TmsIcons.chat,
                      size: 15,
                      color: context.lavender,
                    ),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        context.tr('whatsapp.chat.bot'),
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        context.tr('whatsapp.chat.online'),
                        style: TextStyle(fontSize: 11, color: context.muted),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(10),
              child: Column(
                spacing: 6,
                children: [
                  for (final (me, text) in lines)
                    Align(
                      alignment: me
                          ? AlignmentDirectional.centerEnd
                          : AlignmentDirectional.centerStart,
                      child: Container(
                        constraints: const BoxConstraints(maxWidth: 250),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 7,
                        ),
                        decoration: BoxDecoration(
                          color: me
                              ? DesignColor.purple.withValues(alpha: .22)
                              : context.raised,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          text,
                          style: TextStyle(
                            fontSize: 12.5,
                            height: 1.35,
                            fontWeight: me ? FontWeight.w700 : null,
                            letterSpacing: me ? .6 : null,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The commands the bot understands.
class WhatsAppCommands extends StatelessWidget {
  const WhatsAppCommands({super.key});

  @override
  Widget build(BuildContext context) => DesignCard(
    padding: const EdgeInsets.all(18),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          context.tr('whatsapp.commands.title'),
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 4),
        Text(
          context.tr('whatsapp.commands.intro'),
          style: TextStyle(color: context.muted, fontSize: 13, height: 1.4),
        ),
        const SizedBox(height: DesignSpace.item),
        for (final (command, key) in whatsAppCommands)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: Row(
              spacing: 12,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: context.raised,
                    borderRadius: BorderRadius.circular(7),
                  ),
                  child: Text(
                    command,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      letterSpacing: .4,
                    ),
                  ),
                ),
                Expanded(
                  child: Text(
                    context.tr('whatsapp.commands.$key'),
                    style: TextStyle(color: context.muted, fontSize: 13),
                  ),
                ),
              ],
            ),
          ),
      ],
    ),
  );
}
