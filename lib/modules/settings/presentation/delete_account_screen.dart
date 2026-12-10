import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../shared/design/design_tokens.dart';
import '../../../shared/design/design_widgets.dart';
import '../../../shared/design/tms_icons.dart';
import '../../../shared/widgets/tms_button.dart';
import '../../../shared/widgets/tms_chip.dart';
import '../../../shared/widgets/tms_confirm_dialog.dart';
import '../../../shared/widgets/tms_form_section.dart';
import '../../../shared/widgets/tms_text_field.dart';
import '../../authentication/presentation/widgets/sign_out.dart';
import '../application/delete_account_controller.dart';

/// Settings › Delete account: why they're leaving, what they lose, then a
/// confirmed request. Once sent, the only way on is to sign out.
class DeleteAccountScreen extends ConsumerWidget {
  const DeleteAccountScreen({super.key});

  Future<void> _submit(BuildContext context, WidgetRef ref) async {
    final confirmed = await showTmsConfirmDialog(
      context,
      title: context.tr('settings.delete_account.confirm_title'),
      message: context.tr('settings.delete_account.confirm_message'),
      confirmLabel: context.tr('settings.delete_account.confirm'),
      icon: TmsIcons.delete,
      destructive: true,
    );
    if (!confirmed || !context.mounted) return;
    final sent = await ref.read(deleteAccountProvider.notifier).submit();
    if (!sent && context.mounted) {
      designToast(context, context.tr('settings.delete_account.failed'));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(deleteAccountProvider);
    final notifier = ref.read(deleteAccountProvider.notifier);
    if (state.sent) {
      return PopScope(
        canPop: false,
        child: DesignPage(
          title: context.tr('settings.delete_account.title'),
          leading: const SizedBox.shrink(),
          children: [
            const SizedBox(height: 40),
            DesignEmpty(
              context.tr('settings.delete_account.sent_title'),
              context.tr('settings.delete_account.sent_body'),
              icon: TmsIcons.checkCircle,
            ),
            TmsButton(
              label: context.tr('common.sign_out'),
              onPressed: () => signOutToWelcome(context, ref),
            ),
          ],
        ),
      );
    }
    return DesignPage(
      title: context.tr('settings.delete_account.title'),
      gap: DesignSpace.section,
      children: [
        DesignCard(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 12,
            children: [
              const Icon(TmsIcons.warning, color: DesignColor.red),
              Expanded(
                child: Text(context.tr('settings.delete_account.warning')),
              ),
            ],
          ),
        ),
        TmsFormSection(
          label: context.tr('settings.delete_account.reason'),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final reason in DeletionReason.values)
                TmsChip(
                  label: context.tr(
                    'settings.delete_account.reasons.${reason.name}',
                  ),
                  selected: state.reason == reason,
                  onTap: state.busy ? null : () => notifier.choose(reason),
                ),
            ],
          ),
        ),
        TmsTextField(
          label: context.tr(
            state.reason == DeletionReason.other
                ? 'settings.delete_account.details_required'
                : 'settings.delete_account.details',
          ),
          hint: context.tr('settings.delete_account.details_hint'),
          enabled: !state.busy,
          minLines: 3,
          maxLines: 5,
          onChanged: notifier.describe,
        ),
        CheckboxListTile(
          contentPadding: EdgeInsets.zero,
          controlAffinity: ListTileControlAffinity.leading,
          value: state.understood,
          onChanged: state.busy
              ? null
              : (value) => notifier.understand(value ?? false),
          title: Text(context.tr('settings.delete_account.understand')),
        ),
        TmsButton(
          label: context.tr('settings.delete_account.submit'),
          busy: state.busy,
          busyLabel: context.tr('settings.delete_account.sending'),
          onPressed: state.canSubmit ? () => _submit(context, ref) : null,
        ),
      ],
    );
  }
}
