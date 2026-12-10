import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../shared/design/design_tokens.dart';
import '../../../../shared/design/design_widgets.dart';
import '../../../../shared/design/tms_icons.dart';
import '../../../../shared/kit/qr_painter.dart';
import '../../../../shared/widgets/tms_button.dart';
import '../../domain/whatsapp_link.dart';
import 'whatsapp_ui.dart';

/// Step 2: send LINK to the bot. The button opens the chat with LINK typed
/// in; the QR code opens it on another phone; the number can be copied to
/// message by hand.
class WhatsAppSendStep extends StatelessWidget {
  const WhatsAppSendStep({
    super.key,
    required this.hold,
    required this.onOpened,
    this.onNext,
  });

  /// The number from step 1, when one was given.
  final WhatsAppHold? hold;

  /// WhatsApp opened, so the code comes next.
  final VoidCallback onOpened;

  /// Shown while this is the open step, for people who sent LINK already.
  final VoidCallback? onNext;

  @override
  Widget build(BuildContext context) {
    final chat = whatsAppBotChat();
    final bot = whatsAppBotPhone;
    final muted = TextStyle(color: context.muted, fontSize: 13.5, height: 1.45);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: DesignSpace.item,
      children: [
        Text(
          [
            context.tr(
              bot == null
                  ? 'whatsapp.steps.send.body_no_number'
                  : 'whatsapp.steps.send.body',
            ),
            if (hold case final hold?)
              context.tr(
                'whatsapp.steps.send.from_phone',
                namedArgs: {'phone': prettyWhatsAppPhone(hold.phone)},
              ),
          ].join(' '),
          style: muted,
        ),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            const _Pill(child: _Mono('LINK', spaced: true)),
            if (bot != null) _BotNumber(bot),
          ],
        ),
        if (chat != null) ...[
          TmsButton(
            label: context.tr('whatsapp.steps.send.open'),
            trailingIcon: TmsIcons.openExternal,
            onPressed: () async {
              if (await openWhatsAppBot(context, 'LINK')) onOpened();
            },
          ),
          Row(
            spacing: 14,
            children: [
              Container(
                width: 132,
                height: 132,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Semantics(
                  image: true,
                  label: context.tr('whatsapp.steps.send.scan'),
                  child: CustomPaint(painter: QrPainter(chat.toString())),
                ),
              ),
              Expanded(
                child: Text(
                  context.tr('whatsapp.steps.send.scan'),
                  style: muted,
                ),
              ),
            ],
          ),
        ],
        if (hold case final hold?)
          DesignLabel(
            context.tr(
              'whatsapp.steps.send.until',
              namedArgs: {
                'time': DateFormat.jm(
                  context.locale.toString(),
                ).format(hold.expiresAt),
              },
            ),
          ),
        if (onNext case final next?)
          TmsButton(
            label: context.tr('whatsapp.steps.send.next'),
            outlined: true,
            onPressed: next,
          ),
      ],
    );
  }
}

/// The bot's number, to message by hand, with a copy button.
class _BotNumber extends StatelessWidget {
  const _BotNumber(this.phone);
  final String phone;

  @override
  Widget build(BuildContext context) => _Pill(
    padding: const EdgeInsetsDirectional.only(start: 12),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 6,
      children: [
        Text(
          context.tr('whatsapp.steps.send.to'),
          style: TextStyle(color: context.muted, fontSize: 12),
        ),
        Flexible(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: _Mono(prettyWhatsAppPhone(phone)),
          ),
        ),
        IconButton(
          tooltip: context.tr('whatsapp.steps.send.copy'),
          icon: const Icon(TmsIcons.copy, size: 18),
          onPressed: () async {
            await Clipboard.setData(ClipboardData(text: phone));
            if (context.mounted) {
              designToast(context, context.tr('whatsapp.steps.send.copied'));
            }
          },
        ),
      ],
    ),
  );
}

class _Pill extends StatelessWidget {
  const _Pill({
    required this.child,
    this.padding = const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
  });
  final Widget child;
  final EdgeInsetsGeometry padding;
  @override
  Widget build(BuildContext context) => Container(
    padding: padding,
    decoration: BoxDecoration(
      color: context.raised,
      borderRadius: BorderRadius.circular(12),
    ),
    child: child,
  );
}

class _Mono extends StatelessWidget {
  const _Mono(this.text, {this.spaced = false});
  final String text;
  final bool spaced;
  @override
  Widget build(BuildContext context) => Text(
    text,
    style: TextStyle(
      fontSize: 15,
      fontWeight: FontWeight.w700,
      letterSpacing: spaced ? 3 : .2,
      fontFeatures: const [FontFeature.tabularFigures()],
    ),
  );
}
