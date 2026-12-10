import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../router/tms_routes.dart';
import '../../../workspace/domain/workspace_kind.dart';
import '../../../workspace/presentation/widgets/workspace_quick_add.dart';
import '../../../workspace/presentation/widgets/workspace_ui.dart';
import '../../application/focus_timer.dart';
import '../new_gig_screen.dart';
import 'live_client_form.dart';
import 'web_only_sheet.dart';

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
          showProposalsOnWeb(context);
        case WorkspaceSection.invoices:
          showInvoicesOnWeb(context);
        case WorkspaceSection.gigs:
          openNewGig(context, workspaceId);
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
