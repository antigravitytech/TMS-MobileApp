import 'package:auto_route/auto_route.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../router/tms_routes.dart';
import '../../../shared/design/design_widgets.dart';
import '../../../shared/design/tms_icons.dart';
import '../../../shared/kit/kit.dart';
import '../../authentication/domain/account.dart';
import '../../authentication/presentation/widgets/account_action_form.dart';
import '../../specials/presentation/special_home_shell.dart';
import '../../specials/presentation/widgets/special_widgets.dart';
import '../../../shared/design/design_tokens.dart';
import '../../../shared/kit/kit_visuals.dart';
import '../domain/alumni_board.dart';
import '../data/alumni_dues_repository.dart' show AlumniActivity;
import 'widgets/alumni_groups.dart';
import '../../workspace/domain/local_workspace.dart';
import '../../workspace/domain/workspace_kind.dart';
import '../../workspace/presentation/widgets/workspace_quick_add.dart';
import '../../workspace/presentation/widgets/workspace_ui.dart';
import '../application/alumni_controller.dart';
import '../application/alumni_dues.dart';
import 'widgets/alumni_money.dart';

part 'widgets/alumni_pledge_form.dart';
part 'widgets/alumni_live_forms.dart';
part 'widgets/alumni_live_board.dart';

class AlumniDuesQuickAdd extends StatelessWidget {
  const AlumniDuesQuickAdd({super.key, required this.workspaceId});

  final String workspaceId;

  @override
  Widget build(BuildContext context) => WorkspaceQuickAdd(
    kind: WorkspaceKind.alumni,
    sections: const {
      WorkspaceSection.dues,
      WorkspaceSection.poll,
      WorkspaceSection.notices,
      WorkspaceSection.directory,
    },
    onSection: (section) => switch (section) {
      WorkspaceSection.directory => _showClassmateForm(context, workspaceId),
      WorkspaceSection.poll => _showAlumniPollForm(context, workspaceId),
      WorkspaceSection.notices => _showAlumniNoticeForm(context, workspaceId),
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
      leading: DesignIcon(
        icon: TmsIcons.chevronBack,
        label: context.tr('common.back'),
        onPressed: back,
      ),
      openAccount: () => TmsRoute.account.open(context),
      quickAdd: AlumniDuesQuickAdd(workspaceId: workspace.id),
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
                onAdd: () => _showClassmateForm(context, workspace.id),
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
              AlumniTab.poll => SpecialPoll(
                workspace: state.snapshot.workspace,
                poll: view.poll,
                voters: null,
                busy: busy,
                showAdd: view.poll == null,
                onAdd: () => _showAlumniPollForm(context, workspace.id),
                onVote: (option) async {
                  if (view.poll case final poll?) {
                    try {
                      await controller.vote(poll, option);
                    } on Exception catch (error) {
                      if (context.mounted) {
                        designToast(context, _duesError(context, error));
                      }
                    }
                  }
                },
              ),
              AlumniTab.notices => SpecialNotices(
                workspaceId: workspace.id,
                notices: view.notices,
                intro: 'alumni.live.notices_intro',
                composer: _AlumniNoticeComposer(workspaceId: workspace.id),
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
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialog) => AlertDialog(
      title: Text(dialog.tr('workspaces.remove')),
      content: Text(
        dialog.tr('alumni.live.remove_confirm', namedArgs: {'name': due.title}),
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
  );
  if (confirmed != true || !context.mounted) return;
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
    OutlinedButton(
      onPressed: retry,
      child: Text(context.tr('workspaces.try_again')),
    ),
  ],
);

String _duesError(BuildContext context, Object error) => switch (error) {
  AlumniDuesInputError.name => context.tr('alumni.live.member_required'),
  AlumniDuesInputError.amount => context.tr('alumni.live.amount_required'),
  AlumniDuesInputError.changed => context.tr('alumni.live.pledge_changed'),
  AlumniDuesInputError.notice => context.tr('alumni.live.notice_required'),
  AlumniDuesInputError.question => context.tr('alumni.live.question_required'),
  AlumniDuesInputError.options => context.tr('workspaces.invalid_options'),
  AlumniDuesInputError.existingPoll => context.tr('alumni.live.existing_poll'),
  AlumniDuesInputError.committee => context.tr(
    'alumni.live.committee_required',
  ),
  AlumniDuesInputError.classmate => context.tr(
    'alumni.live.classmate_required',
  ),
  AccountFailure() => accountErrorMessage(context, error),
  _ => context.tr('workspaces.try_again'),
};
