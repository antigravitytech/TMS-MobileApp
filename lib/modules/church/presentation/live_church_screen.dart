import 'package:auto_route/auto_route.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../router/tms_routes.dart';
import '../../../shared/design/design_widgets.dart';
import '../../../shared/design/tms_icons.dart';
import '../../../shared/kit/kit.dart';
import '../../../shared/kit/kit_visuals.dart';
import '../../authentication/application/account_session.dart';
import '../../authentication/domain/account.dart';
import '../../authentication/presentation/widgets/account_action_form.dart';
import '../../specials/presentation/special_home_shell.dart';
import '../../workspace/domain/local_workspace.dart';
import '../../workspace/domain/workspace_kind.dart';
import '../application/church_controller.dart';
import '../application/church_services.dart';
import '../data/church_repository.dart';
import '../domain/church_service.dart';
import '../domain/church_giving.dart';
import '../domain/church_care.dart';
import 'widgets/church_care.dart';
import 'widgets/church_giving.dart';
import 'widgets/church_services.dart';

part 'widgets/church_live_forms.dart';
part 'widgets/church_live_giving.dart';
part 'widgets/church_live_units.dart';
part 'widgets/church_live_unit_forms.dart';

/// Live Church services and giving from the Church API. Units, prayer and
/// first-timers follow in a later checkpoint.
class LiveChurchScreen extends ConsumerWidget {
  const LiveChurchScreen({
    super.key,
    required this.workspace,
    this.initial = ChurchTab.services,
  });

  final LocalWorkspace workspace;
  final ChurchTab initial;

  /// Notices stay in the preview until a church notice workflow exists.
  static const liveTabs = [
    ChurchTab.overview,
    ChurchTab.services,
    ChurchTab.giving,
    ChurchTab.units,
    ChurchTab.prayer,
    ChurchTab.firstTimers,
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tabState = churchControllerProvider((
      workspace.id,
      liveTabs.contains(initial) && initial != ChurchTab.overview
          ? initial
          : ChurchTab.services,
    ));
    final churchState = ref.watch(tabState);
    final tab = churchState.tab;
    final provider = churchServicesProvider(workspace.id);
    final snapshot = ref.watch(provider);
    final controller = ref.read(provider.notifier);
    final names = <String, String>{
      for (final member
          in ref.watch(churchMembersProvider(workspace.id)).value ??
              const <({String id, String name})>[])
        member.id: member.name,
    };
    final account = ref.watch(accountSessionProvider);
    final me = account == null
        ? null
        : '${account.firstName} ${account.lastName}'.trim();
    Future<void> back() async {
      if (!await context.router.maybePop() && context.mounted) {
        TmsRoute.home.reset(context);
      }
    }

    return SpecialHomeShell<ChurchTab>(
      workspace: workspace,
      logoColor: KitColor.avatar(1),
      leading: DesignIcon(
        icon: TmsIcons.chevronBack,
        label: context.tr('common.back'),
        onPressed: back,
      ),
      openAccount: () => TmsRoute.account.open(context),
      tabs: liveTabs,
      selected: tab,
      label: (tab) => context.tr('church.tabs.${tab.name}'),
      onTab: (tab) => tab == ChurchTab.overview
          ? back()
          : ref.read(tabState.notifier).tab(tab),
      body: snapshot.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => ListView(
          padding: const EdgeInsets.all(20),
          children: [
            _churchLoadFeedback(context, error, () => ref.invalidate(provider)),
          ],
        ),
        data: (state) {
          final busy = state.saving || snapshot.isLoading;
          final manage = state.snapshot.canManage;
          final services = {for (final s in state.snapshot.services) s.id: s};
          final now = DateTime.now();
          final view = ChurchView(
            LocalWorkspace(
              id: workspace.id,
              kind: WorkspaceKind.church,
              name: workspace.name,
              records: [
                for (final service in services.values) service.toRecord(names),
                for (final fund in state.snapshot.funds)
                  fund.toRecord(state.snapshot.gifts),
                for (final unit in state.snapshot.units)
                  unit.toRecord(names, account?.id, DateUtils.dateOnly(now)),
                ...state.snapshot.prayers,
                for (final row in state.snapshot.firstTimers)
                  ?churchFirstTimerRecord(row, names),
              ],
            ),
            DateTime.now(),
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
                    ? Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: DesignButton(
                          context.tr('church.live.add_unit'),
                          secondary: true,
                          onPressed: busy
                              ? null
                              : () => _showUnitForm(context, workspace.id),
                        ),
                      )
                    : null,
                unitActions: (record) => switch (state.snapshot.units
                    .where((u) => u.id == record.id)
                    .firstOrNull) {
                  final unit? when manage || unit.ledBy(account?.id) =>
                    _UnitTools(
                      workspaceId: workspace.id,
                      unit: unit,
                      manage: manage,
                      busy: busy,
                    ),
                  _ => null,
                },
              ),
              ChurchTab.prayer => ChurchPrayer(
                view: view,
                state: churchState,
                actions: ref.read(tabState.notifier),
              ),
              ChurchTab.firstTimers => ChurchFirstTimers(
                view: view,
                actions: ref.read(tabState.notifier),
              ),
              ChurchTab.giving => ChurchGiving(
                view: view,
                saveGift: (fund, amount, method, anonymous) async {
                  try {
                    await controller.recordGift(
                      fundId: fund.id,
                      amount: amount,
                      method: method,
                      giver: anonymous ? '' : (me ?? ''),
                    );
                    return null;
                  } on Exception catch (error) {
                    return context.mounted
                        ? _churchError(context, error)
                        : null;
                  }
                },
                footer: _LiveGivingFooter(
                  workspaceId: workspace.id,
                  snapshot: state.snapshot,
                  busy: busy,
                ),
              ),
              _ => ChurchServices(
                view: view,
                saveAttendance: (record, counts) async {
                  try {
                    await controller.recordAttendance(record.id, counts);
                    return true;
                  } on Exception {
                    return false;
                  }
                },
                header: manage
                    ? Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: DesignButton(
                          context.tr('church.live.add_service'),
                          secondary: true,
                          onPressed: busy
                              ? null
                              : () => _showServiceForm(context, workspace.id),
                        ),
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
      ),
    );
  }
}

/// Edit, roster and delete for a service; managers only.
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
    onSelected: (choice) async {
      switch (choice) {
        case 'edit':
          await _showServiceForm(context, workspaceId, service: service);
        case 'roster':
          await _showRosterForm(context, workspaceId, service);
        case 'delete':
          final confirmed = await showDialog<bool>(
            context: context,
            builder: (dialog) => AlertDialog(
              title: Text(dialog.tr('workspaces.remove')),
              content: Text(
                dialog.tr(
                  'workspaces.remove_prompt',
                  namedArgs: {'title': service.title},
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
          if (confirmed != true || !context.mounted) return;
          try {
            await ref
                .read(churchServicesProvider(workspaceId).notifier)
                .deleteService(service);
          } on Exception catch (error) {
            if (context.mounted) {
              designToast(context, _churchError(context, error));
            }
          }
      }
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

Widget _churchLoadFeedback(
  BuildContext context,
  Object error,
  VoidCallback retry,
) => Column(
  crossAxisAlignment: CrossAxisAlignment.stretch,
  children: [
    DesignLabel(_churchError(context, error)),
    OutlinedButton(
      onPressed: retry,
      child: Text(context.tr('workspaces.try_again')),
    ),
  ],
);

String _churchError(BuildContext context, Object error) => switch (error) {
  ChurchInputError.title => context.tr('church.live.title_required'),
  ChurchInputError.time => context.tr('church.live.time_invalid'),
  ChurchInputError.role => context.tr('church.live.role_required'),
  ChurchInputError.person => context.tr('church.live.person_required'),
  ChurchInputError.count => context.tr('church.live.count_invalid'),
  ChurchInputError.changed => context.tr('church.live.changed'),
  ChurchInputError.amount => context.tr('church.live.amount_invalid'),
  ChurchInputError.fund => context.tr('church.live.fund_required'),
  ChurchInputError.builtinFund => context.tr('church.live.builtin_fund'),
  ChurchInputError.pledger => context.tr('church.live.pledger_required'),
  ChurchInputError.text => context.tr('church.live.text_required'),
  ChurchInputError.name => context.tr('church.live.name_required'),
  AccountFailure() => accountErrorMessage(context, error),
  _ => context.tr('workspaces.try_again'),
};
