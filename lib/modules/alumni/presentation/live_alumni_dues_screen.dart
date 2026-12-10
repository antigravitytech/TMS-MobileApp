import 'package:auto_route/auto_route.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../router/tms_routes.dart';
import '../../../shared/design/design_widgets.dart';
import '../../../shared/design/tms_icons.dart';
import '../../../shared/kit/kit.dart';
import '../../authentication/domain/account.dart';
import '../../authentication/presentation/widgets/account_action_form.dart';
import '../../notifications/presentation/widgets/live_notification_bell.dart';
import '../../specials/presentation/special_home_shell.dart';
import '../../specials/presentation/widgets/special_widgets.dart';
import '../../../shared/design/design_tokens.dart';
import '../../../shared/kit/kit_visuals.dart';
import '../domain/alumni_board.dart';
import '../data/alumni_dues_repository.dart'
    show AlumniActivity, AlumniDuesInputError;
import 'widgets/alumni_groups.dart';
import '../../workspace/domain/local_workspace.dart';
import '../../workspace/domain/workspace_kind.dart';
import '../../workspace/presentation/widgets/workspace_quick_add.dart';
import '../../workspace/presentation/widgets/workspace_quick_add_actions.dart';
import '../../admin/application/admin_controller.dart'
    show canManageWorkspaceProvider;
import '../../admin/presentation/widgets/invite_sheet.dart';
import '../../workspace/presentation/widgets/workspace_ui.dart';
import '../../polls/presentation/new_poll_sheet.dart';
import '../../polls/presentation/polls_board.dart';
import '../../../shared/widgets/tms_button.dart';
import '../../../shared/widgets/tms_confirm_dialog.dart';
import '../../../shared/widgets/tms_form_section.dart';
import '../../../shared/widgets/tms_picker_box.dart';
import '../../../shared/widgets/tms_text_field.dart';
import '../application/alumni_controller.dart';
import '../application/alumni_dues.dart';
import 'widgets/alumni_money.dart';
import '../../../shared/widgets/tms_member_picker.dart';
import '../../authentication/application/account_session.dart';

part 'widgets/alumni_pledge_form.dart';
part 'widgets/alumni_live_forms.dart';
part 'widgets/alumni_live_board.dart';
part 'widgets/alumni_committee_forms.dart';

/// Live Alumni quick add, with the prototype's six actions. On the Alumni
/// screen [onTab] switches tabs in place; from Home a tab opens the screen.
/// "Add classmate" invites them to the workspace, so only owners and admins
/// see it.
class AlumniDuesQuickAdd extends ConsumerWidget {
  const AlumniDuesQuickAdd({super.key, required this.workspaceId, this.onTab});

  final String workspaceId;
  final ValueChanged<AlumniTab>? onTab;

  void _tab(BuildContext context, WorkspaceSection section, AlumniTab tab) =>
      onTab != null ? onTab!(tab) : section.open(context);

  @override
  Widget build(BuildContext context, WidgetRef ref) => WorkspaceQuickAdd(
    kind: WorkspaceKind.alumni,
    sections: {
      for (final (_, _, _, section) in quickAddActions(WorkspaceKind.alumni))
        if (section != WorkspaceSection.directory ||
            ref.watch(canManageWorkspaceProvider))
          section,
    },
    onSection: (section) => switch (section) {
      WorkspaceSection.directory => showInviteSheet(context),
      WorkspaceSection.poll => showNewPollSheet(context, workspaceId),
      WorkspaceSection.notices => _showAlumniNoticeForm(context, workspaceId),
      WorkspaceSection.dues => _tab(context, section, AlumniTab.dues),
      WorkspaceSection.committees => _tab(
        context,
        section,
        AlumniTab.committees,
      ),
      WorkspaceSection.tasks => TmsRoute.newTask.open(context),
      _ => section.open(context),
    },
  );
}

/// Live Alumni: dues, the class poll and notices from the Space API.
class LiveAlumniDuesScreen extends ConsumerWidget {
  const LiveAlumniDuesScreen({
    super.key,
    required this.workspace,
    this.initial = AlumniTab.dues,
  });

  final LocalWorkspace workspace;
  final AlumniTab initial;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tabs = alumniControllerProvider((
      workspace.id,
      initial == AlumniTab.overview ? AlumniTab.dues : initial,
    ));
    final tab = ref.watch(tabs);
    final provider = alumniDuesProvider(workspace.id);
    final snapshot = ref.watch(provider);
    final controller = ref.read(provider.notifier);
    Future<void> back() async {
      if (!await context.router.maybePop() && context.mounted) {
        TmsRoute.home.reset(context);
      }
    }

    return SpecialHomeShell<AlumniTab>(
      workspace: workspace,
      logoColor: KitColor.avatar(2),
      // The same header and bar as the alumni home, whichever tab is open.
      notificationBell: LiveNotificationBell(workspaceId: workspace.id),
      profileAction: const SpecialSearchButton(),
      onIdentityTap: () => TmsRoute.profile.open(context),
      quickAdd: AlumniDuesQuickAdd(
        workspaceId: workspace.id,
        onTab: ref.read(tabs.notifier).tab,
      ),
      tabs: const [
        AlumniTab.overview,
        AlumniTab.dues,
        AlumniTab.committees,
        AlumniTab.poll,
        AlumniTab.notices,
        AlumniTab.directory,
      ],
      selected: tab,
      label: (tab) => context.tr('alumni.tabs.${tab.name}'),
      onTab: (tab) =>
          tab == AlumniTab.overview ? back() : ref.read(tabs.notifier).tab(tab),
      body: snapshot.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => ListView(
          padding: const EdgeInsets.all(20),
          children: [
            _duesLoadFeedback(context, error, () => ref.invalidate(provider)),
          ],
        ),
        data: (state) {
          final busy = state.saving || snapshot.isLoading;
          final view = AlumniView(
            state.snapshot.workspace,
            DateTime.now(),
            duesTarget: state.snapshot.target,
          );
          return RefreshIndicator(
            onRefresh: () => busy
                ? Future.value()
                : ref
                      .refresh(provider.future)
                      .then<void>((_) {}, onError: (Object _, StackTrace _) {}),
            child: switch (tab) {
              AlumniTab.committees => _LiveAlumniCommittees(
                workspaceId: workspace.id,
                committees: state.snapshot.committees,
                busy: busy,
              ),
              AlumniTab.directory => AlumniDirectory(
                view: view,
                busy: busy,
                onAdd: ref.watch(canManageWorkspaceProvider)
                    ? () => showInviteSheet(context)
                    : null,
                showAdd: ref.watch(canManageWorkspaceProvider),
                onActivity: (classmate, activity) async {
                  try {
                    await controller.setActivity(
                      classmate,
                      AlumniActivity.values[activity],
                    );
                  } on Exception catch (error) {
                    if (context.mounted) {
                      designToast(context, _duesError(context, error));
                    }
                  }
                },
                onRemove: (classmate) async {
                  if (await _confirm(
                        context,
                        context.tr(
                          'alumni.live.remove_classmate_confirm',
                          namedArgs: {'name': classmate.title},
                        ),
                      ) &&
                      context.mounted) {
                    try {
                      await controller.removeClassmate(classmate);
                    } on Exception catch (error) {
                      if (context.mounted) {
                        designToast(context, _duesError(context, error));
                      }
                    }
                  }
                },
              ),
              AlumniTab.poll => PollsBoard(
                workspaceId: workspace.id,
                intro: 'alumni.live.poll_intro',
              ),
              AlumniTab.notices => SpecialNotices(
                workspaceId: workspace.id,
                notices: view.notices,
                intro: 'alumni.live.notices_intro',
                composer: _AlumniNoticeComposer(workspaceId: workspace.id),
                onRemove: busy
                    ? null
                    : (notice) async {
                        if (!await _confirm(
                              context,
                              context.tr('alumni.live.remove_notice_confirm'),
                            ) ||
                            !context.mounted) {
                          return;
                        }
                        try {
                          await controller.removeNotice(notice);
                        } on Exception catch (error) {
                          if (context.mounted) {
                            designToast(context, _duesError(context, error));
                          }
                        }
                      },
              ),
              _ => AlumniDues(
                view: view,
                busy: busy,
                onAdd: () => _showPledgeForm(context, workspace.id),
                onPay: (due, amount) async {
                  try {
                    await controller.pay(due, amount);
                    return true;
                  } on Exception {
                    return false;
                  }
                },
                onRemove: (due) => _confirmRemove(context, due, controller),
              ),
            },
          );
        },
      ),
    );
  }
}

Future<void> _confirmRemove(
  BuildContext context,
  WorkspaceRecord due,
  AlumniDuesController controller,
) async {
  final confirmed = await _confirm(
    context,
    context.tr('alumni.live.remove_confirm', namedArgs: {'name': due.title}),
  );
  if (!confirmed || !context.mounted) return;
  try {
    await controller.remove(due);
  } on Exception catch (error) {
    if (context.mounted) designToast(context, _duesError(context, error));
  }
}

Widget _duesLoadFeedback(
  BuildContext context,
  Object error,
  VoidCallback retry,
) => Column(
  crossAxisAlignment: CrossAxisAlignment.stretch,
  children: [
    DesignLabel(_duesError(context, error)),
    const SizedBox(height: DesignSpace.label),
    DesignButton(
      context.tr('workspaces.try_again'),
      secondary: true,
      onPressed: retry,
    ),
  ],
);

String _duesError(BuildContext context, Object error) => switch (error) {
  AlumniDuesInputError.name ||
  AlumniDuesInputError.members => context.tr('alumni.live.members_required'),
  AlumniDuesInputError.amount => context.tr('alumni.live.amount_required'),
  AlumniDuesInputError.paid => context.tr('alumni.live.paid_invalid'),
  AlumniDuesInputError.changed => context.tr('alumni.live.pledge_changed'),
  AlumniDuesInputError.notice => context.tr('alumni.live.notice_required'),
  AlumniDuesInputError.committee => context.tr(
    'alumni.live.committee_required',
  ),
  AlumniDuesInputError.todo => context.tr('alumni.live.todo_required'),
  AccountFailure() => accountErrorMessage(context, error),
  _ => context.tr('workspaces.try_again'),
};
