import 'package:auto_route/auto_route.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../router/tms_routes.dart';
import '../../../shared/design/design_tokens.dart';
import '../../../shared/design/design_widgets.dart';
import '../../../shared/design/tms_icons.dart';
import '../../../shared/kit/kit.dart';
import '../../../shared/kit/kit_visuals.dart';
import '../../visitors/domain/visit_pass.dart';
import '../application/estate_gate.dart';
import '../../authentication/domain/account.dart';
import '../../authentication/presentation/widgets/account_action_form.dart';
import '../../specials/presentation/special_home_shell.dart';
import '../../specials/presentation/widgets/special_widgets.dart';
import '../../workspace/domain/local_workspace.dart';
import '../../workspace/domain/workspace_kind.dart';
import '../../workspace/presentation/widgets/workspace_quick_add.dart';
import '../../workspace/presentation/widgets/workspace_ui.dart';
import '../application/estate_controller.dart';
import '../application/estate_space.dart';

part 'widgets/estate_live_forms.dart';
part 'widgets/estate_live_gate.dart';
part 'widgets/estate_gate_sheets.dart';

class EstateQuickAdd extends StatelessWidget {
  const EstateQuickAdd({super.key, required this.workspaceId});

  final String workspaceId;

  @override
  Widget build(BuildContext context) => WorkspaceQuickAdd(
    kind: WorkspaceKind.estate,
    sections: const {
      WorkspaceSection.passes,
      WorkspaceSection.levies,
      WorkspaceSection.issues,
      WorkspaceSection.notices,
      WorkspaceSection.poll,
    },
    onSection: (section) => switch (section) {
      WorkspaceSection.passes => _showGatePassForm(context, workspaceId),
      WorkspaceSection.levies => _showLevyForm(context, workspaceId),
      WorkspaceSection.issues => _showIssueForm(context, workspaceId),
      WorkspaceSection.notices => _showNoticeForm(context, workspaceId),
      WorkspaceSection.poll => _showPollForm(context, workspaceId),
      _ => section.open(context),
    },
  );
}

/// Live Estate: levies, facility issues, notices and the poll from the Space
/// API, and gate passes from the Visitor API.
class LiveEstateScreen extends ConsumerWidget {
  const LiveEstateScreen({
    super.key,
    required this.workspace,
    this.initial = EstateTab.levies,
  });

  final LocalWorkspace workspace;
  final EstateTab initial;

  static const tabs = [
    EstateTab.overview,
    EstateTab.levies,
    EstateTab.passes,
    EstateTab.issues,
    EstateTab.notices,
    EstateTab.poll,
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tabState = estateControllerProvider((
      workspace.id,
      tabs.contains(initial) && initial != EstateTab.overview
          ? initial
          : EstateTab.levies,
    ));
    final tab = ref.watch(tabState).tab;
    final provider = estateSpaceProvider(workspace.id);
    final snapshot = ref.watch(provider);
    final controller = ref.read(provider.notifier);
    Future<void> back() async {
      if (!await context.router.maybePop() && context.mounted) {
        TmsRoute.home.reset(context);
      }
    }

    Future<void> act(Future<void> Function() action) async {
      try {
        await action();
      } on Exception catch (error) {
        if (context.mounted) designToast(context, _estateError(context, error));
      }
    }

    return SpecialHomeShell<EstateTab>(
      workspace: workspace,
      logoColor: KitColor.avatar(3),
      leading: DesignIcon(
        icon: TmsIcons.chevronBack,
        label: context.tr('common.back'),
        onPressed: back,
      ),
      openAccount: () => TmsRoute.account.open(context),
      quickAdd: EstateQuickAdd(workspaceId: workspace.id),
      tabs: tabs,
      selected: tab,
      label: (tab) => context.tr('estate.tabs.${tab.name}'),
      onTab: (tab) => tab == EstateTab.overview
          ? back()
          : ref.read(tabState.notifier).tab(tab),
      body: snapshot.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => ListView(
          padding: const EdgeInsets.all(20),
          children: [
            _estateLoadFeedback(context, error, () => ref.invalidate(provider)),
          ],
        ),
        data: (state) {
          final busy = state.saving || snapshot.isLoading;
          final space = state.snapshot.workspace;
          final view = EstateView(
            space,
            DateTime.now(),
            levyTarget: state.snapshot.target,
          );
          return RefreshIndicator(
            onRefresh: () => busy
                ? Future.value()
                : ref
                      .refresh(provider.future)
                      .then<void>((_) {}, onError: (Object _, StackTrace _) {}),
            child: switch (tab) {
              EstateTab.passes => _LiveEstateGate(workspaceId: workspace.id),
              EstateTab.issues => SpecialStageList(
                workspace: space,
                section: WorkspaceSection.issues,
                records: view.issues,
                stages: issueStages,
                copy: 'estate.issues',
                addLabelKey: 'estate.live.add_issue',
                busy: busy,
                onAdd: () => _showIssueForm(context, workspace.id),
                onStage: (issue, stage) =>
                    act(() => controller.setIssueStage(issue, stage)),
                recordActions: (issue) => IconButton(
                  tooltip: context.tr('workspaces.remove'),
                  icon: const Icon(TmsIcons.delete, size: 17),
                  onPressed: busy
                      ? null
                      : () async {
                          if (await _confirmRemove(context, issue.title) &&
                              context.mounted) {
                            await act(() => controller.removeIssue(issue));
                          }
                        },
                ),
              ),
              EstateTab.notices => SpecialNotices(
                workspaceId: workspace.id,
                notices: view.notices,
                intro: 'estate.live.notices_intro',
                composer: _EstateNoticeComposer(workspaceId: workspace.id),
              ),
              EstateTab.poll => SpecialPoll(
                workspace: space,
                poll: view.poll,
                voters: null,
                busy: busy,
                showAdd: view.poll == null,
                onAdd: () => _showPollForm(context, workspace.id),
                onVote: (option) {
                  if (view.poll case final poll?) {
                    act(() => controller.vote(poll, option));
                  }
                },
              ),
              _ => SpecialCollectionTab(
                workspace: space,
                section: WorkspaceSection.levies,
                records: view.levies,
                target: view.target,
                intro: 'estate.levies_intro',
                record: 'estate.record_levy',
                add: 'estate.add_house',
                busy: busy,
                onAdd: () => _showLevyForm(context, workspace.id),
                onPay: (levy, amount) async {
                  try {
                    await controller.payLevy(levy, amount);
                    return true;
                  } on Exception {
                    return false;
                  }
                },
                paymentFailure: context.tr('estate.live.payment_check_balance'),
              ),
            },
          );
        },
      ),
    );
  }
}

Future<bool> _confirmRemove(BuildContext context, String title) async =>
    await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text(dialog.tr('workspaces.remove')),
        content: Text(
          dialog.tr('workspaces.remove_prompt', namedArgs: {'title': title}),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: Text(dialog.tr('workspaces.cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: Text(dialog.tr('workspaces.remove')),
          ),
        ],
      ),
    ) ==
    true;

Widget _estateLoadFeedback(
  BuildContext context,
  Object error,
  VoidCallback retry,
) => Column(
  crossAxisAlignment: CrossAxisAlignment.stretch,
  children: [
    DesignLabel(_estateError(context, error)),
    OutlinedButton(
      onPressed: retry,
      child: Text(context.tr('workspaces.try_again')),
    ),
  ],
);

String _estateError(BuildContext context, Object error) => switch (error) {
  EstateInputError.house => context.tr('estate.live.house_required'),
  EstateInputError.amount => context.tr('estate.live.amount_required'),
  EstateInputError.changed => context.tr('estate.live.changed'),
  EstateInputError.issue => context.tr('estate.live.issue_required'),
  EstateInputError.notice => context.tr('estate.live.notice_required'),
  EstateInputError.question => context.tr('estate.live.question_required'),
  EstateInputError.options => context.tr('workspaces.invalid_options'),
  EstateInputError.existingPoll => context.tr('estate.live.existing_poll'),
  AccountFailure() => accountErrorMessage(context, error),
  _ => context.tr('workspaces.try_again'),
};
