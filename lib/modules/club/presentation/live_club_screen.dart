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
import '../../specials/presentation/special_home_shell.dart';
import '../../specials/presentation/widgets/special_schedule_list.dart';
import '../../specials/presentation/widgets/special_widgets.dart';
import '../../workspace/domain/local_workspace.dart';
import '../../workspace/domain/workspace_kind.dart';
import '../application/club_controller.dart';
import '../application/club_space.dart';
import 'widgets/club_add_sheet.dart';
import 'widgets/club_quick_add.dart';
import 'widgets/live_club_attendance.dart';

/// Live Club: sessions, fees, attendance and notices from the Space API.
/// Overview is Home, so its tab goes back.
class LiveClubScreen extends ConsumerWidget {
  const LiveClubScreen({
    super.key,
    required this.workspace,
    this.initial = ClubTab.sessions,
  });

  final LocalWorkspace workspace;
  final ClubTab initial;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tabs = clubControllerProvider((
      workspace.id,
      initial == ClubTab.overview ? ClubTab.sessions : initial,
    ));
    final tab = ref.watch(tabs);
    final select = ref.read(tabs.notifier).tab;
    final provider = clubSpaceProvider(workspace.id);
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
        if (context.mounted) designToast(context, clubError(context, error));
      }
    }

    Future<void> remove(WorkspaceRecord record) async {
      final line = record.title.split('\n').first.trim();
      final confirmed = await showTmsConfirmDialog(
        context,
        title: context.tr('workspaces.remove'),
        message: context.tr(
          'club.live.remove_confirm',
          namedArgs: {
            'title': line.length <= 60
                ? line
                : '${line.substring(0, 57).trimRight()}…',
          },
        ),
        confirmLabel: context.tr('workspaces.remove'),
        icon: TmsIcons.delete,
        destructive: true,
      );
      if (confirmed && context.mounted) {
        await act(() => controller.remove(record));
      }
    }

    void add(ClubTab tab) => showClubAdd(context, workspace.id, tab);

    return SpecialHomeShell<ClubTab>(
      workspace: workspace,
      logoColor: KitColor.avatar(6),
      // The same header and bar as the club home, whichever tab is open.
      notificationBell: LiveNotificationBell(workspaceId: workspace.id),
      profileAction: const SpecialSearchButton(),
      onIdentityTap: () => TmsRoute.profile.open(context),
      quickAdd: ClubQuickAdd(workspaceId: workspace.id, onTab: select),
      tabs: ClubTab.values,
      selected: tab,
      label: (tab) => context.tr('club.tabs.${tab.name}'),
      onTab: (tab) => tab == ClubTab.overview ? back() : select(tab),
      body: snapshot.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => ListView(
          padding: const EdgeInsets.all(20),
          children: [
            clubLoadFeedback(context, error, () => ref.invalidate(provider)),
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
              ClubTab.fees => SpecialCollectionTab(
                workspace: state.workspace,
                section: WorkspaceSection.fees,
                records: view.fees,
                target: view.target,
                intro: 'club.fees_intro',
                record: 'club.record_fee',
                add: 'club.add_fee',
                busy: busy,
                onAdd: () => add(ClubTab.fees),
                onPay: (fee, amount) async {
                  try {
                    await controller.payFee(fee, amount);
                    return true;
                  } on Exception {
                    return false;
                  }
                },
                onRemove: busy ? null : remove,
                paymentFailure: context.tr('club.live.payment_check_balance'),
              ),
              ClubTab.notices => SpecialNotices(
                workspaceId: workspace.id,
                notices: view.notices,
                intro: 'club.live.notices_intro',
                composer: ClubNoticeComposer(workspaceId: workspace.id),
                onRemove: busy ? null : remove,
              ),
              ClubTab.attendance => LiveClubAttendance(
                attendance: view.attendance,
                busy: busy,
                onAdd: () => add(ClubTab.attendance),
                onMark: (member, mark) =>
                    act(() => controller.markAttendance(member.id, mark)),
                onRemove: remove,
              ),
              _ => SpecialScheduleList(
                section: WorkspaceSection.sessions,
                introKey: 'club.sessions.intro',
                addKey: 'workspace_quick_add.add_session',
                leadKey: 'club.sessions.lead',
                meetings: view.sessions,
                today: view.today,
                onAdd: busy ? null : () => add(ClubTab.sessions),
                onRemove: busy ? null : remove,
              ),
            },
          );
        },
      ),
    );
  }
}
