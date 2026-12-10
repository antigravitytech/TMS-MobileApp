import 'package:easy_localization/easy_localization.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../shared/design/design_tokens.dart';
import '../../../../shared/design/design_widgets.dart';
import '../../../../shared/design/tms_icons.dart';
import '../../../../shared/widgets/tms_button.dart';
import '../../../../shared/widgets/tms_text_field.dart';
import '../../application/whatsapp_controller.dart';
import '../../domain/whatsapp_link.dart';
import 'whatsapp_send_step.dart';
import 'whatsapp_ui.dart';

/// Linking a number: (1) the number, optional; (2) send LINK to the bot on
/// WhatsApp; (3) the code the bot replies with.
class WhatsAppLinkSteps extends ConsumerStatefulWidget {
  const WhatsAppLinkSteps({super.key});
  @override
  ConsumerState<WhatsAppLinkSteps> createState() => _WhatsAppLinkStepsState();
}

class _WhatsAppLinkStepsState extends ConsumerState<WhatsAppLinkSteps> {
  late final phone = TextEditingController(
    text: ref.read(whatsAppSuggestedPhoneProvider),
  );
  final code = TextEditingController();

  WhatsAppFlowNotifier get _flow => ref.read(whatsAppFlowProvider.notifier);

  @override
  void dispose() {
    phone.dispose();
    code.dispose();
    super.dispose();
  }

  Future<void> _number() async {
    FocusScope.of(context).unfocus();
    try {
      final hold = await _flow.submitNumber(phone.text);
      if (hold != null && mounted) {
        designToast(
          context,
          context.tr(
            'whatsapp.steps.number.saved',
            namedArgs: {'phone': prettyWhatsAppPhone(hold.phone)},
          ),
        );
      }
    } catch (error) {
      if (mounted) whatsAppErrorToast(context, error);
    }
  }

  Future<void> _code() async {
    try {
      if (await _flow.submitCode(code.text) && mounted) {
        FocusScope.of(context).unfocus();
        designToast(context, context.tr('whatsapp.linked.done'));
      }
    } catch (error) {
      if (mounted) whatsAppErrorToast(context, error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final flow = ref.watch(whatsAppFlowProvider);
    final hold = flow.hold;
    return DesignCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            context.tr('whatsapp.steps.title'),
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          Text(
            context.tr('whatsapp.steps.intro'),
            style: TextStyle(color: context.muted, fontSize: 13, height: 1.4),
          ),
          const SizedBox(height: DesignSpace.page),
          _StepRow(
            number: 1,
            title: context.tr('whatsapp.steps.number.title'),
            optional: true,
            active: flow.step == WhatsAppStep.number,
            done: flow.reached(WhatsAppStep.send),
            child: flow.step == WhatsAppStep.number
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: DesignSpace.item,
                    children: [
                      _Body(context.tr('whatsapp.steps.number.body')),
                      TmsTextField(
                        label: context.tr('whatsapp.steps.number.label'),
                        controller: phone,
                        keyboardType: TextInputType.phone,
                        textInputAction: TextInputAction.done,
                        autofillHints: const [AutofillHints.telephoneNumber],
                        errorText: switch (flow.phoneIssue) {
                          final issue? => whatsAppIssueText(context, issue),
                          null => null,
                        },
                        onChanged: (_) => _flow.clearIssues(),
                        onSubmitted: (_) => _number(),
                      ),
                      TmsButton(
                        label: context.tr('whatsapp.steps.number.continue'),
                        busy: flow.busy,
                        onPressed: _number,
                      ),
                      TextButton(
                        onPressed: flow.busy ? null : _flow.skipNumber,
                        child: Text(context.tr('whatsapp.steps.number.skip')),
                      ),
                    ],
                  )
                : hold == null
                ? null
                : Row(
                    children: [
                      Expanded(child: _Body(prettyWhatsAppPhone(hold.phone))),
                      TextButton(
                        onPressed: _flow.editNumber,
                        child: Text(context.tr('whatsapp.steps.number.change')),
                      ),
                    ],
                  ),
          ),
          _StepRow(
            number: 2,
            title: context.tr('whatsapp.steps.send.title'),
            active: flow.step == WhatsAppStep.send,
            done: flow.reached(WhatsAppStep.code),
            child: flow.reached(WhatsAppStep.send)
                ? WhatsAppSendStep(
                    hold: hold,
                    onOpened: _flow.toCode,
                    onNext: flow.step == WhatsAppStep.send
                        ? _flow.toCode
                        : null,
                  )
                : null,
          ),
          _StepRow(
            number: 3,
            title: context.tr('whatsapp.steps.code.title'),
            active: flow.step == WhatsAppStep.code,
            last: true,
            child: flow.step == WhatsAppStep.code
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: DesignSpace.item,
                    children: [
                      _Body(context.tr('whatsapp.steps.code.body')),
                      TmsTextField(
                        label: context.tr('whatsapp.steps.code.label'),
                        controller: code,
                        keyboardType: TextInputType.number,
                        textInputAction: TextInputAction.done,
                        autofillHints: const [AutofillHints.oneTimeCode],
                        errorText: switch (flow.codeIssue) {
                          final issue? => whatsAppIssueText(context, issue),
                          null => null,
                        },
                        onChanged: (_) => _flow.clearIssues(),
                        onSubmitted: (_) => _code(),
                      ),
                      TmsButton(
                        label: context.tr('whatsapp.steps.code.submit'),
                        busyLabel: context.tr('whatsapp.steps.code.linking'),
                        busy: flow.busy,
                        onPressed: _code,
                      ),
                    ],
                  )
                : null,
          ),
        ],
      ),
    );
  }
}

class _Body extends StatelessWidget {
  const _Body(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Text(
    text,
    style: TextStyle(color: context.muted, fontSize: 13.5, height: 1.45),
  );
}

/// A numbered step: a circle that fills in when done, a line down to the
/// next step, and the step's content while it's open.
class _StepRow extends StatelessWidget {
  const _StepRow({
    required this.number,
    required this.title,
    required this.active,
    this.done = false,
    this.optional = false,
    this.last = false,
    this.child,
  });
  final int number;
  final String title;
  final bool active, done, optional, last;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final on = active || done;
    return Stack(
      children: [
        if (!last)
          PositionedDirectional(
            start: 14.25,
            top: 34,
            bottom: 4,
            child: Container(
              width: 1.5,
              color: done
                  ? DesignColor.purple.withValues(alpha: .6)
                  : context.outline,
            ),
          ),
        Padding(
          padding: EdgeInsets.only(bottom: last ? 0 : DesignSpace.page),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 12,
            children: [
              AnimatedContainer(
                duration: DesignMotion.fast,
                width: 30,
                height: 30,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: done
                      ? DesignColor.purple
                      : active
                      ? DesignColor.purple.withValues(alpha: .15)
                      : context.raised,
                  border: active && !done
                      ? Border.all(color: DesignColor.purple, width: 1.5)
                      : null,
                ),
                child: done
                    ? const Icon(TmsIcons.check, size: 17)
                    : Text(
                        '$number',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: active ? context.lavender : context.muted,
                        ),
                      ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 5),
                      child: Wrap(
                        spacing: 8,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            title,
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                              color: on ? null : context.muted,
                            ),
                          ),
                          if (optional)
                            DesignLabel(context.tr('whatsapp.steps.optional')),
                        ],
                      ),
                    ),
                    AnimatedSize(
                      duration: DesignMotion.fast,
                      alignment: Alignment.topCenter,
                      child: child == null
                          ? const SizedBox(width: double.infinity)
                          : Padding(
                              padding: const EdgeInsets.only(top: 8),
                              child: child,
                            ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
