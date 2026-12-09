import 'package:auto_route/auto_route.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../router/tms_routes.dart';
import '../../../shared/design/design_widgets.dart';
import '../../../shared/design/tms_icons.dart';
import '../../../shared/kit/kit.dart';
import '../../../shared/kit/kit_visuals.dart';
import '../../specials/presentation/special_home_shell.dart';
import '../../specials/presentation/widgets/special_widgets.dart';
import '../../workspace/domain/local_workspace.dart';
import '../../workspace/domain/workspace_kind.dart';
import '../application/committee_board.dart';
import '../application/committee_controller.dart';
import 'widgets/committee_add_sheet.dart';
import 'widgets/committee_tabs.dart';
import 'widgets/live_committee_minutes.dart';

class LiveCommitteeScreen extends ConsumerWidget {
  const LiveCommitteeScreen({
    super.key,
    required this.workspace,
    required this.initial,
  });

  final LocalWorkspace workspace;
  final CommitteeTab initial;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tabProvider = committeeControllerProvider((workspace.id, initial));
    final tab = ref.watch(tabProvider);
    final select = ref.read(tabProvider.notifier).tab;
    final provider = committeeBoardProvider(workspace.id);
    final snapshot = ref.watch(provider);
    final board = ref.read(provider.notifier);

    return SpecialHomeShell<CommitteeTab>(
      workspace: workspace,
      logoColor: KitColor.avatar(7),
      leading: DesignIcon(
        icon: TmsIcons.chevronBack,
        label: context.tr('common.back'),
        onPressed: () async {
          if (!await context.router.maybePop() && context.mounted) {
            TmsRoute.home.reset(context);
          }
        },
      ),
      openAccount: () => TmsRoute.account.open(context),
      quickAdd: CommitteeQuickAdd(workspaceId: workspace.id),
      tabs: const [
        CommitteeTab.overview,
        CommitteeTab.meetings,
        CommitteeTab.actions,
        CommitteeTab.minutes,
        CommitteeTab.decisions,
      ],
      selected: tab,
      label: (tab) => context.tr('committee.tabs.${tab.name}'),
      onTab: select,
      body: snapshot.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => ListView(
          padding: const EdgeInsets.all(20),
          children: [
            DesignLabel(committeeSaveError(context, error)),
            OutlinedButton(
              onPressed: () => ref.invalidate(provider),
              child: Text(context.tr('workspaces.try_again')),
            ),
          ],
        ),
        data: (state) {
          final view = CommitteeView(state.workspace, DateTime.now());
          final busy = state.saving || snapshot.isLoading;
          Future<void> act(Future<void> Function() action) async {
            try {
              await action();
            } on Exception catch (error) {
              if (context.mounted) {
                designToast(context, committeeSaveError(context, error));
              }
            }
          }

          Widget remove(WorkspaceRecord record) => IconButton(
            tooltip: context.tr('committee.live.remove'),
            icon: const Icon(TmsIcons.delete, size: 17),
            onPressed: busy
                ? null
                : () async {
                    if (await _confirmRemoval(context, record) &&
                        context.mounted) {
                      await act(() => board.remove(record));
                    }
                  },
          );
          return RefreshIndicator(
            onRefresh: () => busy
                ? Future.value()
                : ref
                      .refresh(provider.future)
                      .then<void>((_) {}, onError: (Object _, StackTrace _) {}),
            child: switch (tab) {
              CommitteeTab.meetings => SpecialMeetingList(
                workspace: workspace,
                section: WorkspaceSection.meetings,
                records: view.meetings,
                replies: const [],
                copy: 'committee.meetings',
                introKey: 'committee.live.meetings_intro',
                busy: busy,
                onAdd: () => showCommitteeAdd(
                  context,
                  workspace.id,
                  WorkspaceSection.meetings,
                ),
                recordActions: (record) => Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    if (record.status == WorkspaceStatus.done)
                      KitStatus(
                        context.tr('committee.live.held'),
                        KitColor.done,
                      ),
                    TextButton(
                      onPressed: busy
                          ? null
                          : () => act(() => board.toggleHeld(record)),
                      child: Text(
                        context.tr(
                          record.status == WorkspaceStatus.done
                              ? 'committee.live.reopen_meeting'
                              : 'committee.live.mark_held',
                        ),
                      ),
                    ),
                    remove(record),
                  ],
                ),
              ),
              CommitteeTab.actions => SpecialStageList(
                workspace: workspace,
                section: WorkspaceSection.actions,
                records: view.actions,
                stages: actionStages,
                copy: 'committee.actions',
                addLabelKey: 'committee.live.add_action',
                reopenLabelKey: 'committee.live.reopen_action',
                busy: busy,
                onAdd: () => showCommitteeAdd(
                  context,
                  workspace.id,
                  WorkspaceSection.actions,
                ),
                onStage: (record, stage) =>
                    act(() => board.setStage(record, stage)),
                recordActions: remove,
              ),
              CommitteeTab.minutes => LiveCommitteeMinutes(
                minutes: view.minutes,
                onAdd: busy
                    ? null
                    : () => showCommitteeAdd(
                        context,
                        workspace.id,
                        WorkspaceSection.minutes,
                      ),
              ),
              CommitteeTab.decisions => SpecialPoll(
                workspace: workspace,
                poll: view.decision,
                voters: null,
                section: WorkspaceSection.decisions,
                intro: 'committee.decisions_intro',
                busy: busy,
                showAdd: view.decision == null,
                onAdd: () => showCommitteeAdd(
                  context,
                  workspace.id,
                  WorkspaceSection.decisions,
                ),
                onVote: (option) {
                  if (view.decision case final poll?) {
                    act(() => board.vote(poll, option));
                  }
                },
              ),
              CommitteeTab.overview => CommitteeOverview(
                view: view,
                onTab: select,
                live: true,
              ),
            },
          );
        },
      ),
    );
  }
}

Future<bool> _confirmRemoval(
  BuildContext context,
  WorkspaceRecord record,
) async =>
    await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text(dialog.tr('committee.live.remove')),
        content: Text(
          dialog.tr(
            'committee.live.remove_confirm',
            namedArgs: {'title': record.title},
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: Text(dialog.tr('committee.live.cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: Text(dialog.tr('committee.live.remove')),
          ),
        ],
      ),
    ) ??
    false;
