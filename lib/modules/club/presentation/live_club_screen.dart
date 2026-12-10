import 'package:auto_route/auto_route.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../router/tms_routes.dart';
import '../../../shared/design/design_widgets.dart';
import '../../../shared/design/tms_icons.dart';
import '../../../shared/kit/kit.dart';
import '../../../shared/kit/kit_visuals.dart';
import '../../authentication/domain/account.dart';
import '../../authentication/presentation/widgets/account_action_form.dart';
import '../../specials/presentation/special_home_shell.dart';
import '../../specials/presentation/widgets/special_compose.dart';
import '../../specials/presentation/widgets/special_meetings.dart';
import '../../specials/presentation/widgets/special_notices.dart';
import '../../specials/presentation/widgets/special_records.dart';
import '../../specials/presentation/widgets/special_schedule_form.dart';
import '../../workspace/domain/local_workspace.dart';
import '../../workspace/domain/workspace_kind.dart';
import '../../workspace/presentation/widgets/workspace_quick_add.dart';
import '../../workspace/presentation/widgets/workspace_ui.dart';
import '../application/club_controller.dart';
import '../application/club_space.dart';
import 'widgets/club_tabs.dart';

part 'widgets/club_fee_form.dart';
part 'widgets/club_notice_composer.dart';
part 'widgets/club_attendance_form.dart';

class ClubQuickAdd extends StatelessWidget {
  const ClubQuickAdd({super.key, required this.workspaceId, this.onAttendance});

  final String workspaceId;
  final VoidCallback? onAttendance;

  @override
  Widget build(BuildContext context) => WorkspaceQuickAdd(
    kind: WorkspaceKind.club,
    sections: const {
      WorkspaceSection.sessions,
      WorkspaceSection.fees,
      WorkspaceSection.attendance,
      WorkspaceSection.notices,
    },
    onSection: (section) => switch (section) {
      WorkspaceSection.fees => _showClubFeeForm(context, workspaceId),
      WorkspaceSection.notices => _showClubNoticeForm(context, workspaceId),
      WorkspaceSection.attendance =>
        (onAttendance ?? () => WorkspaceSection.attendance.open(context))(),
      _ => _showClubSessionForm(context, workspaceId),
    },
  );
}

class LiveClubScreen extends ConsumerWidget {
  const LiveClubScreen({
    super.key,
    required this.workspace,
    required this.initial,
  });

  final LocalWorkspace workspace;
  final ClubTab initial;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tabs = clubControllerProvider((workspace.id, initial));
    final tab = ref.watch(tabs);
    final select = ref.read(tabs.notifier).tab;
    final provider = clubSpaceProvider(workspace.id);
    final snapshot = ref.watch(provider);
    final controller = ref.read(provider.notifier);

    return SpecialHomeShell<ClubTab>(
      workspace: workspace,
      logoColor: KitColor.avatar(6),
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
      quickAdd: ClubQuickAdd(
        workspaceId: workspace.id,
        onAttendance: () => select(ClubTab.attendance),
      ),
      tabs: const [
        ClubTab.overview,
        ClubTab.sessions,
        ClubTab.fees,
        ClubTab.attendance,
        ClubTab.notices,
      ],
      selected: tab,
      label: (tab) => context.tr('club.tabs.${tab.name}'),
      onTab: select,
      body: snapshot.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => ListView(
          padding: const EdgeInsets.all(20),
          children: [
            _loadFeedback(context, error, () => ref.invalidate(provider)),
          ],
        ),
        data: (state) {
          final view = ClubView(state.workspace, DateTime.now());
          final busy = state.saving || snapshot.isLoading;
          return RefreshIndicator(
            onRefresh: () => busy
                ? Future.value()
                : ref
                      .refresh(provider.future)
                      .then<void>((_) {}, onError: (Object _, StackTrace _) {}),
            child: switch (tab) {
              ClubTab.overview => ClubOverview(
                view: view,
                onTab: select,
                live: true,
              ),
              ClubTab.fees => SpecialCollectionTab(
                workspace: state.workspace,
                section: WorkspaceSection.fees,
                records: view.fees,
                target: view.target,
                intro: 'club.fees_intro',
                record: 'club.record_fee',
                add: 'club.add_fee',
                busy: busy,
                onAdd: () => _showClubFeeForm(context, workspace.id),
                onPay: (fee, amount) async {
                  try {
                    await controller.payFee(fee, amount);
                    return true;
                  } on Exception {
                    return false;
                  }
                },
                paymentFailure: context.tr('club.live.payment_check_balance'),
              ),
              ClubTab.notices => SpecialNotices(
                workspaceId: workspace.id,
                notices: view.notices,
                intro: 'club.live.notices_intro',
                composer: _ClubNoticeComposer(workspaceId: workspace.id),
              ),
              ClubTab.attendance => ClubAttendance(
                view: view,
                live: true,
                busy: busy,
                onAdd: () => _showClubAttendanceForm(context, workspace.id),
                onMark: (member, mark) async {
                  try {
                    await controller.markAttendance(member.id, mark);
                  } on Exception catch (error) {
                    if (context.mounted) {
                      designToast(context, _clubError(context, error));
                    }
                  }
                },
              ),
              _ => SpecialMeetingList(
                workspace: state.workspace,
                section: WorkspaceSection.sessions,
                records: view.sessions,
                replies: const [],
                copy: 'club.sessions',
                busy: busy,
                onAdd: () => _showClubSessionForm(context, workspace.id),
                recordActions: (session) => _SessionActions(
                  session: session,
                  busy: busy,
                  onHeld: () => controller.toggleHeld(session.id),
                  onRemove: () => controller.remove(session.id),
                ),
              ),
            },
          );
        },
      ),
    );
  }
}

class _SessionActions extends StatelessWidget {
  const _SessionActions({
    required this.session,
    required this.busy,
    required this.onHeld,
    required this.onRemove,
  });

  final WorkspaceRecord session;
  final bool busy;
  final Future<void> Function() onHeld, onRemove;

  Future<void> _run(
    BuildContext context,
    Future<void> Function() action,
  ) async {
    try {
      await action();
    } on Exception catch (error) {
      if (context.mounted) designToast(context, _clubError(context, error));
    }
  }

  @override
  Widget build(BuildContext context) {
    final held = session.status == WorkspaceStatus.done;
    return Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        if (held) KitStatus(context.tr('club.live.held'), KitColor.done),
        TextButton(
          onPressed: busy ? null : () => _run(context, onHeld),
          child: Text(
            context.tr(held ? 'club.live.reopen' : 'club.live.mark_held'),
          ),
        ),
        IconButton(
          tooltip: context.tr('workspaces.remove'),
          icon: const Icon(TmsIcons.delete, size: 17),
          onPressed: busy
              ? null
              : () async {
                  final confirmed = await showDialog<bool>(
                    context: context,
                    builder: (dialog) => AlertDialog(
                      title: Text(dialog.tr('workspaces.remove')),
                      content: Text(
                        dialog.tr(
                          'club.live.remove_confirm',
                          namedArgs: {'title': session.title},
                        ),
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
                  if (confirmed == true && context.mounted) {
                    await _run(context, onRemove);
                  }
                },
        ),
      ],
    );
  }
}

Future<void> _showClubSessionForm(
  BuildContext context,
  String workspaceId,
) async {
  await designSheet<void>(
    context,
    title: context.tr('workspace_quick_add.add_session'),
    builder: (_) => Consumer(
      builder: (context, ref, _) {
        final provider = clubSpaceProvider(workspaceId);
        final snapshot = ref.watch(provider);
        return SpecialScheduleForm(
          onSave: ref.read(provider.notifier).add,
          errorMessage: _clubError,
          dateKey: 'club.live.date',
          timeKey: 'club.live.time',
          venueKey: 'club.live.venue',
          leadKey: 'club.live.lead',
          noteKey: 'club.live.note',
          busy: snapshot.isLoading || snapshot.value?.saving == true,
          ready: snapshot.value != null,
          loadFeedback: switch (snapshot.error) {
            final error? => _loadFeedback(
              context,
              error,
              () => ref.invalidate(provider),
            ),
            null => null,
          },
        );
      },
    ),
  );
}

Widget _loadFeedback(BuildContext context, Object error, VoidCallback retry) =>
    Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DesignLabel(_clubError(context, error)),
        OutlinedButton(
          onPressed: retry,
          child: Text(context.tr('workspaces.try_again')),
        ),
      ],
    );

String _clubError(BuildContext context, Object error) => switch (error) {
  ClubSessionInputError.title => context.tr('club.live.title_required'),
  ClubSessionInputError.date => context.tr('club.live.date_required'),
  ClubFeeInputError.member => context.tr('club.live.member_name_required'),
  ClubFeeInputError.amount => context.tr('club.live.fee_amount_required'),
  ClubNoticeInputError.text => context.tr('club.live.notice_required'),
  ClubAttendanceInputError.name => context.tr('club.live.member_name_required'),
  AccountFailure() => accountErrorMessage(context, error),
  _ => context.tr('workspaces.try_again'),
};
