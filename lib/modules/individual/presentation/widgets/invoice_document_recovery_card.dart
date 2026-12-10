import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../l10n/network_failure_localization.dart';
import '../../../../shared/design/design_widgets.dart';
import '../../../authentication/domain/account.dart';
import '../../../workspace/domain/local_workspace.dart';
import '../../application/individual_space.dart';
import '../../application/invoice_recovery.dart';

class InvoiceDocumentRecoveryCard extends ConsumerStatefulWidget {
  const InvoiceDocumentRecoveryCard({
    super.key,
    required this.workspaceId,
    required this.record,
    this.stored = true,
    this.onSaved,
  });

  final String workspaceId;
  final WorkspaceRecord record;
  final bool stored;
  final VoidCallback? onSaved;

  @override
  ConsumerState<InvoiceDocumentRecoveryCard> createState() =>
      _InvoiceDocumentRecoveryCardState();
}

class _InvoiceDocumentRecoveryCardState
    extends ConsumerState<InvoiceDocumentRecoveryCard> {
  bool saving = false;

  Future<void> retry() async {
    if (saving) return;
    final messenger = ScaffoldMessenger.of(context);
    final message = context.tr('individual.invoice.document_saved');
    final onSaved = widget.onSaved;
    setState(() => saving = true);
    try {
      await ref
          .read(individualSpaceProvider(widget.workspaceId).notifier)
          .retryInvoiceDocument(widget.record.id);
      if (messenger.mounted) {
        messenger.showSnackBar(
          SnackBar(behavior: SnackBarBehavior.floating, content: Text(message)),
        );
      }
      onSaved?.call();
    } on Exception catch (error) {
      if (mounted) designToast(context, invoiceRecoveryError(context, error));
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => DesignCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 10,
      children: [
        DesignTitle(context.tr('individual.invoice.document_pending')),
        DesignLabel(
          context.tr(
            'individual.invoice.document_pending_note',
            namedArgs: {'number': widget.record.title},
          ),
        ),
        if (!widget.stored)
          DesignLabel(context.tr('individual.invoice.document_not_stored')),
        DesignButton(
          context.tr('individual.invoice.retry_document'),
          onPressed: saving ? null : retry,
        ),
        if (saving) const LinearProgressIndicator(),
      ],
    ),
  );
}

String invoiceRecoveryError(BuildContext context, Object error) =>
    switch (error) {
      AccountFailure(:final type) => type.localizedMessage(context),
      InvoiceRecoveryUnavailable() => context.tr(
        'individual.invoice.recovery_unavailable',
      ),
      _ => context.tr('workspaces.try_again'),
    };
