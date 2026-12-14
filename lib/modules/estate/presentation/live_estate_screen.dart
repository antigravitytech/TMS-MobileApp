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
import '../../../shared/widgets/tms_button.dart';
import '../../../shared/widgets/tms_chip.dart';
import '../../../shared/widgets/tms_confirm_dialog.dart';
import '../../../shared/widgets/tms_form_section.dart';
import '../../../shared/widgets/tms_member_picker.dart';
import '../../../shared/widgets/tms_picker_box.dart';
import '../../../shared/widgets/tms_text_field.dart';
import '../../admin/application/admin_controller.dart'
    show canManageWorkspaceProvider;
import '../../admin/presentation/widgets/invite_sheet.dart';
import '../../authentication/application/account_session.dart';
import '../../notifications/presentation/widgets/live_notification_bell.dart';
import '../../polls/presentation/new_poll_sheet.dart';
import '../../polls/presentation/polls_board.dart';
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
import '../../../shared/widgets/tms_icon_action.dart';
import '../data/estate_space_repository.dart' show EstateResident;

part 'widgets/estate_live_forms.dart';
part 'widgets/estate_record_forms.dart';
part 'widgets/estate_live_gate.dart';
part 'widgets/estate_gate_sheets.dart';

/// Live Estate quick add, with the prototype's six actions. On the Estate
/// screen [onTab] switches tabs in place; from Home a tab opens the screen.
class EstateQuickAdd extends StatelessWidget {
  const EstateQuickAdd({super.key, required this.workspaceId, this.onTab});

  final String workspaceId;
  final ValueChanged<EstateTab>? onTab;

  @override
  Widget build(BuildContext context) => WorkspaceQuickAdd(
    kind: WorkspaceKind.estate,
    onSection: (section) => switch (section) {
      WorkspaceSection.passes => _showGatePassForm(context, workspaceId),
      WorkspaceSection.levies => _showLevyForm(context, workspaceId),
      WorkspaceSection.issues => _showIssueForm(context, workspaceId),
      WorkspaceSection.notices => _showNoticeForm(context, workspaceId),
      WorkspaceSection.poll => showNewPollSheet(context, workspaceId).then((_) {
        if (onTab case final tab?) tab(EstateTab.poll);
      }),
      WorkspaceSection.tasks => TmsRoute.newTask.open(context),
      _ => section.open(context),
    },
  );
}

/// Live Estate: levies, facility issues and notices from the Space API,
/// polls from the Poll API and gate passes from the Visitor API.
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

    Future<void> remove(String message, Future<void> Function() action) async {
      if (await _confirm(context, message) && context.mounted) {
        await act(action);
      }
    }

    return SpecialHomeShell<EstateTab>(
      workspace: workspace,
      logoColor: KitColor.avatar(3),
      // The same header and bar as the estate home, whichever tab is open.
      notificationBell: LiveNotificationBell(workspaceId: workspace.id),
      profileAction: const SpecialSearchButton(),
      onIdentityTap: () => TmsRoute.profile.open(context),
      quickAdd: EstateQuickAdd(
        workspaceId: workspace.id,
        onTab: ref.read(tabState.notifier).tab,
      ),
      tabs: tabs,
      selected: tab,
      label: (tab) => context.tr('estate.tabs.${tab.name}'),
      onTab: (tab) => tab == EstateTab.overview
          ? back()
          : ref.read(tabState.notifier).tab(tab),
      body: switch (tab) {
        // Gate passes and polls have their own APIs, so they show even
        // while the Space API is loading or failing.
        EstateTab.passes => _LiveEstateGate(workspaceId: workspace.id),
        EstateTab.poll => PollsBoard(
          workspaceId: workspace.id,
          intro: 'estate.live.poll_intro',
        ),
        _ => snapshot.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, _) => ListView(
            padding: const EdgeInsets.all(20),
            children: [
              _estateLoadFeedback(
                context,
                error,
                () => ref.invalidate(provider),
              ),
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
                        .then<void>(
                          (_) {},
                          onError: (Object _, StackTrace _) {},
                        ),
              child: switch (tab) {
                EstateTab.issues => _LiveEstateIssues(
                  workspaceId: workspace.id,
                  space: space,
                  issues: view.issues,
                  busy: busy,
                  onStage: (issue, stage) =>
                      act(() => controller.setIssueStage(issue, stage)),
                  onRemove: (issue) => remove(
                    context.tr(
                      'workspaces.remove_prompt',
                      namedArgs: {'title': issue.title},
                    ),
                    () => controller.removeIssue(issue),
                  ),
                ),
                EstateTab.notices => SpecialNotices(
                  workspaceId: workspace.id,
                  notices: view.notices,
                  intro: 'estate.live.notices_intro',
                  composer: _EstateNoticeComposer(workspaceId: workspace.id),
                  onRemove: busy
                      ? null
                      : (notice) => remove(
                          context.tr('estate.live.remove_notice_confirm'),
                          () => controller.removeNotice(notice),
                        ),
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
                  onRemove: (levy) => remove(
                    context.tr(
                      'estate.live.remove_levy_confirm',
                      namedArgs: {'name': levy.title},
                    ),
                    () => controller.removeLevy(levy),
                  ),
                  paymentFailure: context.tr(
                    'estate.live.payment_check_balance',
                  ),
                ),
              },
            );
          },
        ),
      },
    );
  }
}

/// Facility issues, with each assignee's name in place of their user id.
class _LiveEstateIssues extends ConsumerWidget {
  const _LiveEstateIssues({
    required this.workspaceId,
    required this.space,
    required this.issues,
    required this.busy,
    required this.onStage,
    required this.onRemove,
  });

  final String workspaceId;
  final LocalWorkspace space;
  final List<WorkspaceRecord> issues;
  final bool busy;
  final void Function(WorkspaceRecord, int) onStage;
  final ValueChanged<WorkspaceRecord> onRemove;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final names = {
      for (final person
          in ref.watch(estateMembersProvider(workspaceId)).value ??
              const <EstateResident>[])
        person.id: person.name,
    };
    return SpecialStageList(
      workspace: space,
      section: WorkspaceSection.issues,
      records: [
        for (final issue in issues)
          issue.copyWith(person: names[issue.person] ?? issue.person),
      ],
      stages: issueStages,
      copy: 'estate.issues',
      addLabelKey: 'estate.live.add_issue',
      personKey: 'estate.live.assigned_to',
      busy: busy,
      onAdd: () => _showIssueForm(context, workspaceId),
      onStage: onStage,
      recordActions: (issue) => TmsIconAction(
        icon: TmsIcons.delete,
        tooltip: context.tr('workspaces.remove'),
        onTap: busy ? null : () => onRemove(issue),
      ),
    );
  }
}

/// Asks before a removal, in the app's destructive dialog.
Future<bool> _confirm(BuildContext context, String message) =>
    showTmsConfirmDialog(
      context,
      title: context.tr('workspaces.remove'),
      message: message,
      confirmLabel: context.tr('workspaces.remove'),
      icon: TmsIcons.delete,
      destructive: true,
    );

Widget _estateLoadFeedback(
  BuildContext context,
  Object error,
  VoidCallback retry,
) => Column(
  crossAxisAlignment: CrossAxisAlignment.stretch,
  spacing: 12,
  children: [
    DesignLabel(_estateError(context, error)),
    TmsButton(
      label: context.tr('workspaces.try_again'),
      outlined: true,
      onPressed: retry,
    ),
  ],
);

String _estateError(BuildContext context, Object error) => switch (error) {
  EstateInputError.house => context.tr('estate.live.house_required'),
  EstateInputError.amount => context.tr('estate.live.amount_required'),
  EstateInputError.paid => context.tr('estate.live.paid_invalid'),
  EstateInputError.changed => context.tr('estate.live.changed'),
  EstateInputError.issue => context.tr('estate.live.issue_required'),
  EstateInputError.notice => context.tr('estate.live.notice_required'),
  AccountFailure() => accountErrorMessage(context, error),
  _ => context.tr('workspaces.try_again'),
};
