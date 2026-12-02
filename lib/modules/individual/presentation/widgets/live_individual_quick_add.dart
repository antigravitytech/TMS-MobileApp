import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../router/tms_routes.dart';
import '../../../workspace/domain/workspace_kind.dart';
import '../../../workspace/presentation/widgets/workspace_quick_add.dart';
import '../../../workspace/presentation/widgets/workspace_ui.dart';
import '../../application/focus_timer.dart';
import 'gig_template_sheet.dart';
import 'live_client_form.dart';
import 'live_proposal_sheet.dart';
import 'new_invoice_sheet.dart';

class LiveIndividualQuickAdd extends ConsumerWidget {
  const LiveIndividualQuickAdd({super.key, required this.workspaceId});
  final String workspaceId;

  @override
  Widget build(BuildContext context, WidgetRef ref) => WorkspaceQuickAdd(
    kind: WorkspaceKind.individual,
    onSection: (section) {
      switch (section) {
        case WorkspaceSection.tasks:
          TmsRoute.newTask.open(context);
        case WorkspaceSection.clients:
          showLiveClientForm(context, workspaceId);
        case WorkspaceSection.proposals:
          showLiveProposal(context, workspaceId);
        case WorkspaceSection.invoices:
          showNewInvoiceSheet(context, workspaceId);
        case WorkspaceSection.gigs:
          startGigFromTemplate(context, ref, workspaceId);
        case WorkspaceSection.time:
          // Starts tracking now; Time shows it running and can stop it.
          ref.read(focusTimerProvider(workspaceId)).start();
          WorkspaceSection.time.open(context);
        default:
          section.open(context);
      }
    },
  );
}
