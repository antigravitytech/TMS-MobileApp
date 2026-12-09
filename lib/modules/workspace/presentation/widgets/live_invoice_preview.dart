import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/config/environment.dart';
import '../../../../shared/design/design_widgets.dart';
import '../../../individual/application/individual_space.dart';
import '../../domain/local_workspace.dart';
import 'workspace_document.dart';

/// The invoice preview. A live invoice's lines, discount and VAT live in
/// its document, which loads when the preview opens.
class LiveInvoicePreview extends ConsumerWidget {
  const LiveInvoicePreview({
    super.key,
    required this.workspaceId,
    required this.record,
  });
  final String workspaceId;
  final WorkspaceRecord record;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(environmentProvider).isLive) {
      return WorkspaceDocumentPreview(record: record);
    }
    final document = invoiceDocumentProvider((workspaceId, record));
    return switch (ref.watch(document)) {
      AsyncValue(value: final full?) => WorkspaceDocumentPreview(record: full),
      AsyncValue(hasError: true) => DesignButton(
        context.tr('workspaces.try_again'),
        onPressed: () => ref.invalidate(document),
      ),
      _ => const Center(child: CircularProgressIndicator()),
    };
  }
}
