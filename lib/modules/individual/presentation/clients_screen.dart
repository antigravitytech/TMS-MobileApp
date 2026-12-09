import 'package:easy_localization/easy_localization.dart';
import '../../../shared/widgets/tms_chip.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/environment.dart';
import '../../../router/tms_routes.dart';
import '../../../shared/design/design_tokens.dart';
import '../../../shared/design/design_widgets.dart';
import '../../../shared/design/tms_icons.dart';
import '../../workspace/domain/local_workspace.dart';
import '../../workspace/domain/workspace_kind.dart';
import '../../../shared/kit/kit_controls.dart';
import '../../../shared/kit/kit.dart';
import '../../../shared/kit/kit_visuals.dart';
import '../../workspace/presentation/widgets/workspace_record_form.dart';
import '../../workspace/presentation/widgets/workspace_ui.dart';
import '../application/client_directory.dart';
import '../application/clients_controller.dart';
import '../application/individual_space.dart';
import '../domain/project_sharing.dart';
import 'widgets/client_detail_sheet.dart';
import 'widgets/client_widgets.dart';
import 'widgets/live_client_form.dart';
import 'widgets/live_proposal_sheet.dart';
import 'widgets/web_only_sheet.dart';
import 'widgets/project_sharing_sheet.dart';

/// Clients and Proposals, switched with a segment as in the prototype.
class ClientsScreen extends ConsumerWidget {
  const ClientsScreen({
    super.key,
    required this.workspace,
    this.proposals = false,
  });
  final LocalWorkspace workspace;
  final bool proposals;

  @override
  Widget build(BuildContext c, WidgetRef ref) {
    final args = (workspace.id, proposals);
    final state = ref.watch(clientsControllerProvider(args));
    final actions = ref.read(clientsControllerProvider(args).notifier);
    final live = ref.watch(environmentProvider).isLive;
    final spaceProvider = individualSpaceProvider(workspace.id);
    final space = ref.watch(spaceProvider);
    final section = state.proposals
        ? WorkspaceSection.proposals
        : WorkspaceSection.clients;
    final proposalsList = state.proposals
        ? ref.watch(clientRecordsProvider((workspace.id, section)))
        : const <WorkspaceRecord>[];
    final clients = state.proposals
        ? const <ClientDirectoryEntry>[]
        : ref.watch(clientDirectoryProvider(workspace.id));
    final collaborators = live && !state.proposals
        ? ref.watch(clientCollaboratorsProvider(workspace.id))
        : null;
    final stages = state.proposals ? proposalStages : clientStages;
    bool matches(String stage) =>
        state.filter == 'all' || state.filter == stage;
    final visibleProposals = proposalsList.where(
      (proposal) => matches(proposal.stage),
    );
    final visibleClients = clients.where((client) => matches(client.stage));
    final recordStages = state.proposals
        ? proposalsList.map((proposal) => proposal.stage)
        : clients.map((client) => client.stage);

    void feedback(ClientChange result, {bool approval = false}) {
      if (!c.mounted) return;
      final key = switch (result) {
        ClientChange.unavailable =>
          approval
              ? 'individual.proposal_approval_unavailable'
              : 'workspaces.change_unavailable',
        ClientChange.failed => 'workspaces.try_again',
        _ => null,
      };
      if (key != null) designToast(c, c.tr(key));
    }

    Future<void> edit([WorkspaceRecord? record]) async {
      // New proposals are made on the web for now; existing ones still open.
      if (record == null && section == WorkspaceSection.proposals) {
        await showProposalsOnWeb(c);
        return;
      }
      if (live && section == WorkspaceSection.proposals) {
        await showLiveProposal(c, workspace.id, record: record);
        return;
      }
      if (live && section == WorkspaceSection.clients) {
        await showLiveClientForm(c, workspace.id);
        return;
      }
      final draft = await editWorkspaceRecord(
        c,
        workspace,
        section,
        record: record,
      );
      if (draft == null || !c.mounted) return;
      feedback(await actions.save(draft.record, draft.others));
    }

    Future<bool> stage(WorkspaceRecord r, String s) async {
      final result = await actions.setStage(r, s);
      feedback(result, approval: r.section == WorkspaceSection.proposals);
      final ok = result == ClientChange.saved;
      if (ok && c.mounted && r.section == WorkspaceSection.proposals) {
        designToast(
          c,
          c.tr(
            s == 'sent' ? 'individual.sent_toast' : 'individual.accepted_toast',
            namedArgs: {'name': r.title},
          ),
        );
      }
      return ok;
    }

    return Scaffold(
      backgroundColor: c.background,
      bottomNavigationBar: const WorkspaceNavigation(
        kind: WorkspaceKind.individual,
        active: TmsRoute.more,
      ),
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            KitHeader(
              title: c.tr(
                state.proposals
                    ? 'workspaces.sections.proposals.title'
                    : 'workspaces.sections.clients.title',
              ),
              subtitle: c.tr(
                state.proposals
                    ? 'individual.proposals_sub'
                    : 'individual.clients_sub',
              ),
              back: c.tr('common.back'),
              action: !space.hasValue || state.saving
                  ? null
                  : KitIconButton(
                      primary: true,
                      icon: TmsIcons.add,
                      tooltip: section.addLabel(c),
                      onPressed: edit,
                    ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: KitSegment<bool>(
                values: const [false, true],
                selected: state.proposals,
                label: (p) => c.tr(
                  p
                      ? 'workspaces.sections.proposals.title'
                      : 'workspaces.sections.clients.title',
                ),
                onChanged: actions.tab,
              ),
            ),
            const SizedBox(height: 12),
            TmsChipRow(
              children: [
                for (final f in ['all', ...stages])
                  TmsChip(
                    label: f == 'all'
                        ? c.tr('common.all')
                        : c.tr('individual.stages.$f'),
                    count: f == 'all'
                        ? recordStages.length
                        : recordStages.where((stage) => stage == f).length,
                    selected: state.filter == f,
                    onTap: () => actions.filter(f),
                  ),
              ],
            ),
            Expanded(
              child: AnimatedSwitcher(
                duration: DesignMotion.fast,
                child: !space.hasValue && collaborators?.hasValue != true
                    ? Center(
                        child: space.hasError
                            ? DesignButton(
                                c.tr('workspaces.try_again'),
                                onPressed: () => ref.invalidate(spaceProvider),
                              )
                            : const CircularProgressIndicator(),
                      )
                    : ListView(
                        key: ValueKey(state.proposals),
                        padding: const EdgeInsets.fromLTRB(20, 14, 20, 30),
                        children: [
                          if (live && !state.proposals) ...[
                            DesignButton(
                              c.tr('individual.sharing.project_access'),
                              secondary: true,
                              icon: TmsIcons.share,
                              onPressed: () =>
                                  chooseProjectToShare(c, workspace.id),
                            ),
                            const SizedBox(height: 12),
                            if (space.hasError)
                              _ClientSourceRetry(
                                label: c.tr(
                                  'individual.sharing.directory_failed',
                                ),
                                onRetry: () => ref.invalidate(spaceProvider),
                              ),
                            if (collaborators?.hasError == true)
                              _ClientSourceRetry(
                                label: c.tr(
                                  'individual.sharing.collaborators_failed',
                                ),
                                onRetry: () => ref.invalidate(
                                  clientCollaboratorsProvider(workspace.id),
                                ),
                              )
                            else if (collaborators?.isLoading == true)
                              const LinearProgressIndicator(),
                          ],
                          if ((state.proposals
                                  ? visibleProposals.isEmpty
                                  : visibleClients.isEmpty) &&
                              collaborators?.isLoading != true &&
                              (!live ||
                                  state.proposals ||
                                  (!space.hasError &&
                                      collaborators?.hasError != true)))
                            KitCard(
                              child: Text(
                                c.tr(
                                  'workspaces.sections.${section.name}.empty',
                                ),
                                style: TextStyle(color: c.muted),
                              ),
                            )
                          else if (!state.proposals &&
                              visibleClients.isNotEmpty)
                            KitList(
                              children: [
                                for (final client in visibleClients)
                                  ClientRow(
                                    key: ValueKey(client.key),
                                    client: client,
                                    onTap: () => showClientSheet(
                                      c,
                                      workspaceId: workspace.id,
                                      client: client,
                                      live: live,
                                      onStage: stage,
                                    ),
                                  ),
                              ],
                            )
                          else
                            for (final (i, p) in visibleProposals.indexed)
                              Padding(
                                key: ValueKey(p.id),
                                padding: const EdgeInsets.only(bottom: 10),
                                child: DesignEntrance(
                                  order: i,
                                  child: ProposalCard(
                                    proposal: p,
                                    onOpen: () => edit(p),
                                    onStage: (s) => stage(p, s),
                                  ),
                                ),
                              ),
                          if (!state.proposals) ...[
                            const SizedBox(height: 14),
                            ClientSeesCard(live: live),
                          ],
                        ],
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ClientSourceRetry extends StatelessWidget {
  const _ClientSourceRetry({required this.label, required this.onRetry});
  final String label;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => ListTile(
    title: Text(label),
    trailing: TextButton(
      onPressed: onRetry,
      child: Text(context.tr('workspaces.try_again')),
    ),
  );
}
