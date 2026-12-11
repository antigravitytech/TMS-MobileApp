import 'package:auto_route/auto_route.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../router/tms_routes.dart';
import '../../../shared/design/design_widgets.dart';
import '../../../shared/design/tms_icons.dart';
import '../../../shared/kit/kit.dart';
import '../../authentication/application/account_session.dart';
import '../../notifications/presentation/widgets/live_notification_bell.dart';
import '../../specials/presentation/special_home_shell.dart';
import '../../workspace/domain/local_workspace.dart';
import '../../workspace/domain/workspace_kind.dart';
import '../application/church_controller.dart';
import '../application/church_live_view.dart';
import '../application/church_services.dart';
import '../domain/church_service.dart';
import 'widgets/church_care.dart';
import 'widgets/church_feedback.dart';
import 'widgets/church_giving.dart';
import 'widgets/church_giving_forms.dart';
import 'widgets/church_live_giving.dart';
import 'widgets/church_live_units.dart';
import 'widgets/church_notices.dart';
import 'widgets/church_quick_add.dart';
import 'widgets/church_service_forms.dart';
import 'widgets/church_services.dart';
import 'widgets/church_unit_forms.dart';

/// Live Church from the Church API: services, giving, units, prayer
/// requests and first-timers, with notices from the workspace's space.
/// The header, bottom bar and quick add match the Church home.
class LiveChurchScreen extends ConsumerWidget {
  const LiveChurchScreen({
    super.key,
    required this.workspace,
    this.initial = ChurchTab.services,
  });

  final LocalWorkspace workspace;
  final ChurchTab initial;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tabState = churchControllerProvider((
      workspace.id,
      initial == ChurchTab.overview ? ChurchTab.services : initial,
    ));
    final churchState = ref.watch(tabState);
    final tab = churchState.tab;
    Future<void> back() async {
      if (!await context.router.maybePop() && context.mounted) {
        TmsRoute.home.reset(context);
      }
    }

    return SpecialHomeShell<ChurchTab>(
      workspace: workspace,
      logoColor: KitColor.avatar(1),
      notificationBell: LiveNotificationBell(workspaceId: workspace.id),
      profileAction: const SpecialSearchButton(),
      onIdentityTap: () => TmsRoute.profile.open(context),
      quickAdd: ChurchQuickAdd(workspaceId: workspace.id),
      tabs: ChurchTab.values,
      selected: tab,
      label: (tab) => context.tr('church.tabs.${tab.name}'),
      onTab: (tab) => tab == ChurchTab.overview
          ? back()
          : ref.read(tabState.notifier).tab(tab),
      body: tab == ChurchTab.notices
          ? LiveChurchNotices(workspaceId: workspace.id)
          : _ChurchBody(
              workspace: workspace,
              tab: tab,
              state: churchState,
              actions: ref.read(tabState.notifier),
            ),
    );
  }
}

class _ChurchBody extends ConsumerWidget {
  const _ChurchBody({
    required this.workspace,
    required this.tab,
    required this.state,
    required this.actions,
  });
  final LocalWorkspace workspace;
  final ChurchTab tab;
  final ChurchState state;
  final ChurchController actions;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = churchServicesProvider(workspace.id);
    final snapshot = ref.watch(provider);
    final me = ref.watch(accountSessionProvider)?.id;
    return snapshot.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (error, _) => ListView(
        padding: const EdgeInsets.all(20),
        children: [
          ChurchLoadFeedback(
            error: error,
            retry: () => ref.invalidate(provider),
          ),
        ],
      ),
      data: (data) {
        final busy = data.saving || snapshot.isLoading;
        final church = data.snapshot;
        final manage = church.canManage;
        final services = {for (final s in church.services) s.id: s};
        final view =
            ref.watch(churchLiveViewProvider((workspace.id, workspace.name))) ??
            ChurchView(
              LocalWorkspace(
                id: workspace.id,
                kind: WorkspaceKind.church,
                name: workspace.name,
                records: const [],
              ),
              DateTime.now(),
            );
        Widget button(String label, VoidCallback open) => Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: DesignButton(
            context.tr(label),
            secondary: true,
            onPressed: busy ? null : open,
          ),
        );
        return RefreshIndicator(
          onRefresh: () => busy
              ? Future.value()
              : ref
                    .refresh(provider.future)
                    .then<void>((_) {}, onError: (Object _, StackTrace _) {}),
          child: switch (tab) {
            ChurchTab.units => ChurchUnits(
              view: view,
              header: manage
                  ? button(
                      'church.live.add_unit',
                      () => showChurchUnitForm(context, workspace.id),
                    )
                  : null,
              unitActions: (record) => switch (church.units
                  .where((u) => u.id == record.id)
                  .firstOrNull) {
                final unit? => ChurchUnitTools(
                  workspaceId: workspace.id,
                  unit: unit,
                  manage: manage,
                  leads: unit.ledBy(me),
                  busy: busy,
                ),
                null => null,
              },
            ),
            ChurchTab.prayer => ChurchPrayer(
              view: view,
              state: state,
              actions: actions,
            ),
            ChurchTab.firstTimers => ChurchFirstTimers(
              view: view,
              actions: actions,
            ),
            ChurchTab.giving => ChurchGiving(
              view: view,
              onRecord: manage
                  ? () => showChurchGiftForm(
                      context,
                      workspaceId: workspace.id,
                      funds: church.funds,
                    )
                  : null,
              footer: ChurchLiveGivingFooter(
                workspaceId: workspace.id,
                snapshot: church,
                busy: busy,
              ),
            ),
            _ => ChurchServices(
              view: view,
              canCount: manage,
              saveAttendance: (record, counts) async {
                try {
                  await ref
                      .read(provider.notifier)
                      .recordAttendance(record.id, counts);
                  return true;
                } on Exception {
                  return false;
                }
              },
              header: manage
                  ? button(
                      'church.live.add_service',
                      () => showChurchServiceForm(context, workspace.id),
                    )
                  : null,
              serviceActions: manage
                  ? (record) => switch (services[record.id]) {
                      final service? => _ServiceActions(
                        workspaceId: workspace.id,
                        service: service,
                        busy: busy,
                      ),
                      null => const SizedBox.shrink(),
                    }
                  : null,
            ),
          },
        );
      },
    );
  }
}

/// Edit, roster and remove for a service; managers only.
class _ServiceActions extends ConsumerWidget {
  const _ServiceActions({
    required this.workspaceId,
    required this.service,
    required this.busy,
  });

  final String workspaceId;
  final ChurchService service;
  final bool busy;

  @override
  Widget build(BuildContext context, WidgetRef ref) => PopupMenuButton<String>(
    tooltip: context.tr('church.live.service_actions'),
    enabled: !busy,
    icon: const Icon(TmsIcons.more, size: 18),
    onSelected: (choice) => switch (choice) {
      'edit' => showChurchServiceForm(context, workspaceId, service: service),
      'roster' => showChurchRosterForm(context, workspaceId, service),
      _ => confirmChurchRemove(
        context,
        service.title,
        () => ref
            .read(churchServicesProvider(workspaceId).notifier)
            .deleteService(service),
      ),
    },
    itemBuilder: (menu) => [
      PopupMenuItem(value: 'edit', child: Text(menu.tr('church.live.edit'))),
      PopupMenuItem(
        value: 'roster',
        child: Text(menu.tr('church.live.roster')),
      ),
      PopupMenuItem(value: 'delete', child: Text(menu.tr('workspaces.remove'))),
    ],
  );
}
