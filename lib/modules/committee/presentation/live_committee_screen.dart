import 'package:auto_route/auto_route.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../router/tms_routes.dart';
import '../../../shared/design/design_widgets.dart';
import '../../../shared/design/tms_icons.dart';
import '../../../shared/kit/kit.dart';
import '../../../shared/widgets/tms_confirm_dialog.dart';
import '../../notifications/presentation/widgets/live_notification_bell.dart';
import '../../polls/presentation/polls_board.dart';
import '../../specials/presentation/special_home_shell.dart';
import '../../specials/presentation/widgets/special_schedule_list.dart';
import '../../specials/presentation/widgets/special_widgets.dart';
import '../../workspace/domain/local_workspace.dart';
import '../../workspace/domain/workspace_kind.dart';
import '../application/committee_board.dart';
import '../application/committee_controller.dart';
import 'widgets/committee_add_sheet.dart';
import 'widgets/committee_quick_add.dart';
import 'widgets/live_committee_minutes.dart';
import '../../../shared/widgets/tms_icon_action.dart';

/// Live Committee: meetings, action items and minutes from the Space API
/// and decisions from the Poll API. Overview is Home, so its tab goes back.
class LiveCommitteeScreen extends ConsumerWidget {
  const LiveCommitteeScreen({
    super.key,
    required this.workspace,
    this.initial = CommitteeTab.meetings,
  });

  final LocalWorkspace workspace;
  final CommitteeTab initial;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tabProvider = committeeControllerProvider((
      workspace.id,
      initial == CommitteeTab.overview ? CommitteeTab.meetings : initial,
    ));
    final tab = ref.watch(tabProvider);
    final select = ref.read(tabProvider.notifier).tab;
    final provider = committeeBoardProvider(workspace.id);
    final snapshot = ref.watch(provider);
    final board = ref.read(provider.notifier);
    Future<void> back() async {
      if (!await context.router.maybePop() && context.mounted) {
        TmsRoute.home.reset(context);
      }
    }

    Future<void> act(Future<void> Function() action) async {
      try {
        await action();
      } on Exception catch (error) {
        if (context.mounted) {
          designToast(context, committeeSaveError(context, error));
        }
      }
    }

    Future<void> remove(WorkspaceRecord record) async {
      final confirmed = await showTmsConfirmDialog(
        context,
        title: context.tr('workspaces.remove'),
        message: context.tr(
          'committee.live.remove_confirm',
          namedArgs: {'title': _short(record.title)},
        ),
        confirmLabel: context.tr('workspaces.remove'),
        icon: TmsIcons.delete,
        destructive: true,
      );
      if (confirmed && context.mounted) await act(() => board.remove(record));
    }

    void add(WorkspaceSection section) =>
        showCommitteeAdd(context, workspace.id, section);

    return SpecialHomeShell<CommitteeTab>(
      workspace: workspace,
      logoColor: KitColor.avatar(7),
      // The same header and bar as the committee home, whichever tab is open.
      notificationBell: LiveNotificationBell(workspaceId: workspace.id),
      profileAction: const SpecialSearchButton(),
      onIdentityTap: () => TmsRoute.profile.open(context),
      quickAdd: CommitteeQuickAdd(workspaceId: workspace.id, onTab: select),
      tabs: CommitteeTab.values,
      selected: tab,
      label: (tab) => context.tr('committee.tabs.${tab.name}'),
      onTab: (tab) => tab == CommitteeTab.overview ? back() : select(tab),
      body: switch (tab) {
        // Decisions have their own API, so they show even while the Space
        // API is loading or failing.
        CommitteeTab.decisions => PollsBoard(
          workspaceId: workspace.id,
          intro: 'committee.decisions_intro',
        ),
        _ => snapshot.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, _) => ListView(
            padding: const EdgeInsets.all(20),
            children: [
              committeeLoadFeedback(
                context,
                error,
                () => ref.invalidate(provider),
              ),
            ],
          ),
          data: (state) {
            final view = CommitteeView(state.workspace, DateTime.now());
            final busy = state.saving || snapshot.isLoading;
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
                CommitteeTab.actions => _LiveCommitteeActions(
                  view: view,
                  busy: busy,
                  onAdd: () => add(WorkspaceSection.actions),
                  onStage: (record, stage) =>
                      act(() => board.setStage(record, stage)),
                  onRemove: remove,
                ),
                CommitteeTab.minutes => LiveCommitteeMinutes(
                  minutes: view.minutes,
                  today: view.today,
                  onAdd: busy ? null : () => add(WorkspaceSection.minutes),
                  onActions: busy
                      ? null
                      : (minutes) => act(() async {
                          final added = await board.actionsFromMinutes(minutes);
                          if (!context.mounted) return;
                          designToast(
                            context,
                            added == 0
                                ? context.tr('committee.live.no_new_jobs')
                                : context.plural(
                                    'committee.form.actions_added',
                                    added,
                                  ),
                          );
                          if (added > 0) select(CommitteeTab.actions);
                        }),
                  onRemove: busy ? null : remove,
                ),
                _ => SpecialScheduleList(
                  section: WorkspaceSection.meetings,
                  introKey: 'committee.meetings.intro',
                  addKey: 'workspace_quick_add.schedule_meeting',
                  leadKey: 'committee.meetings.chair',
                  meetings: view.meetings,
                  today: view.today,
                  onAdd: busy ? null : () => add(WorkspaceSection.meetings),
                  onRemove: busy ? null : remove,
                ),
              },
            );
          },
        ),
      },
    );
  }
}

/// Minutes can run long; the dialog names only their opening words.
String _short(String title) {
  final line = title.split('\n').first.trim();
  return line.length <= 60 ? line : '${line.substring(0, 57).trimRight()}…';
}

/// Action items, with each owner's name in place of their user id.
class _LiveCommitteeActions extends ConsumerWidget {
  const _LiveCommitteeActions({
    required this.view,
    required this.busy,
    required this.onAdd,
    required this.onStage,
    required this.onRemove,
  });

  final CommitteeView view;
  final bool busy;
  final VoidCallback onAdd;
  final void Function(WorkspaceRecord, int) onStage;
  final ValueChanged<WorkspaceRecord> onRemove;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final names = {
      for (final person
          in ref.watch(committeeMembersProvider(view.space.id)).value ??
              const [])
        person.id: person.name,
    };
    return SpecialStageList(
      workspace: view.space,
      section: WorkspaceSection.actions,
      records: [
        for (final action in view.actions)
          action.copyWith(person: names[action.person] ?? action.person),
      ],
      stages: actionStages,
      copy: 'committee.actions',
      addLabelKey: 'committee.live.add_action',
      reopenLabelKey: 'committee.live.reopen_action',
      personKey: 'committee.live.owner_line',
      busy: busy,
      onAdd: onAdd,
      onStage: onStage,
      recordActions: (action) => TmsIconAction(
        icon: TmsIcons.delete,
        tooltip: context.tr('workspaces.remove'),
        onTap: busy ? null : () => onRemove(action),
      ),
    );
  }
}
