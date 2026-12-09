import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../shared/design/design_tokens.dart';
import '../../../shared/design/design_widgets.dart';
import '../../../shared/design/tms_icons.dart';
import '../../authentication/domain/account.dart';
import '../../bills/application/bills_controller.dart';
import '../../bills/presentation/widgets/bills_widgets.dart';
import '../../home/application/live_home.dart';
import '../../home/data/live_dashboard_data.dart';
import '../../workspace/domain/local_workspace.dart';
import '../../workspace/domain/workspace_kind.dart';
import '../../workspace/presentation/widgets/workspace_ui.dart';
import '../application/family_home_actions.dart';
import '../application/family_quick_add.dart';
import '../data/family_home_api.dart';
import '../data/family_home_records.dart';
import '../data/family_home_view.dart';
import 'widgets/family_home_input.dart';
import 'widgets/family_home_metric.dart';
import 'widgets/family_home_sections.dart';
import 'widgets/live_family_home_rows.dart';
import 'widgets/live_family_quick_add.dart';

class LiveFamilyOverview extends ConsumerWidget {
  const LiveFamilyOverview({
    super.key,
    required this.workspace,
    required this.account,
    required this.data,
  });

  final LocalWorkspace workspace;
  final Account account;
  final LiveHomeData data;

  Future<void> _save(
    BuildContext context,
    Future<void> Function() action,
  ) async {
    try {
      await action();
    } on Exception catch (error) {
      if (context.mounted) {
        designToast(context, familyHomeError(context, error));
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final view = FamilyHomeView(data, workspace, DateTime.now());
    final actions = ref.read(
      familyHomeActionsProvider(data.workspace).notifier,
    );
    final busy =
        ref.watch(familyHomeActionsProvider(data.workspace)) ||
        ref.watch(liveHomeProvider(data.workspace)).isLoading;
    final members = ref.watch(familyHomeMembersProvider(workspace.id));
    final people = familyHouseholdRecords(
      members.value ?? const [],
      data.object('workspace'),
    ).where((person) => person.fields['userId'] != null).toList();
    final leader = view.balances(people).firstOrNull;
    final number = NumberFormat.decimalPattern(context.locale.toString());
    final familyUnavailable = data.failed.contains('family');
    final due = view.billsDue;
    final errands = view.errands;
    final upcoming = view.upcoming;
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 84),
      children: [
        Text(
          context.tr('home.greeting', namedArgs: {'name': account.firstName}),
          style: Theme.of(
            context,
          ).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 8),
        Text(
          view.attentionUnavailable
              ? context.tr('family_home.attention_partial')
              : context.plural(
                  'family_home.attention',
                  view.attentionCount,
                  namedArgs: {'n': number.format(view.attentionCount)},
                ),
          style: TextStyle(color: context.muted),
        ),
        const SizedBox(height: 20),
        const LiveFamilyShortcuts(),
        const SizedBox(height: 26),
        DesignTitle(context.tr('workspaces.today_at_home')),
        const SizedBox(height: 12),
        for (var row = 0; row < 2; row++)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Row(
              spacing: 10,
              children: [
                for (var column = 0; column < 2; column++)
                  Expanded(
                    child: FamilyHomeMetric(
                      index: row * 2 + column,
                      workspace: workspace,
                      live: true,
                      schoolCount: view.schoolCheckCount,
                      billsDue: due,
                    ),
                  ),
              ],
            ),
          ),
        const SizedBox(height: 16),
        DesignTitle(context.tr('dashboard.needs_you')),
        const SizedBox(height: 8),
        _NeedsAttention(view: view, actions: actions, busy: busy, save: _save),
        const SizedBox(height: 24),
        DesignTitle(context.tr('family_home.coming_up')),
        const SizedBox(height: 12),
        if (upcoming.isEmpty)
          DesignCard(
            padding: EdgeInsets.symmetric(vertical: 20, horizontal: 16),
            child: DesignLabel(
              context.tr('family_home.no_upcoming'),
              centered: true,
            ),
          )
        else
          FamilyUpcomingPanel(workspace: workspace.copyWith(records: upcoming)),
        // if (people.isNotEmpty) ...[
        //   const SizedBox(height: 10),
        //   OutlinedButton(
        //     onPressed: busy
        //         ? null
        //         : () => showFamilyHomeAward(context, data.workspace, people),
        //     child: Text(context.tr('family_home.give_points')),
        //   ),
        // ],
        const SizedBox(height: 16),
        DesignTitle(
          context.tr('family_home.errands_money'),
          action: context.tr('family_home.add_errand'),
          onTap: () => openFamilyQuickAdd(context, FamilyQuickKind.errand),
        ),
        // const SizedBox(height: 8),
        if (familyUnavailable)
          DesignCard(
            padding: EdgeInsets.symmetric(vertical: 20),
            child: DesignLabel(context.tr('home.live_partial'), centered: true),
          )
        else if (errands.isEmpty)
          DesignCard(
            padding: EdgeInsets.symmetric(vertical: 20),
            child: DesignLabel(
              context.tr('family_home.no_errands'),
              centered: true,
            ),
          )
        else
          DesignCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                for (final errand in errands)
                  LiveFamilyHomeRow(
                    icon: TmsIcons.shoppingBag,
                    color: DesignColor.purple,
                    title: errand.title,
                    details: [
                      if (errand.person.isNotEmpty) errand.person,
                      if (errand.amount > 0)
                        context.tr(
                          'family_home.cash_given',
                          namedArgs: {'amount': naira(context, errand.amount)},
                        ),
                      if (errand.fields['spentRecorded'] == 'true')
                        context.tr(
                          'family_home.cash_spent',
                          namedArgs: {'amount': naira(context, errand.paid)},
                        ),
                      if (!errand.flagged && errand.amount > errand.paid)
                        context.tr(
                          'family_home.cash_change',
                          namedArgs: {
                            'amount': naira(context, errand.outstanding),
                          },
                        ),
                      if (errand.flagged)
                        context.tr('family_reference.received'),
                    ].join(' · '),
                    actions: [
                      if (!errand.flagged && errand.amount > errand.paid)
                        OutlinedButton(
                          onPressed: busy
                              ? null
                              : () => _save(
                                  context,
                                  () => actions.settleErrand(errand.id),
                                ),
                          child: Text(
                            context.tr('family_reference.change_received'),
                          ),
                        ),
                    ],
                  ),
              ],
            ),
          ),
        const SizedBox(height: 24),
        DesignTitle(
          context.tr('family_home.points_rewards'),
          action: context.tr('workspaces.points_board'),
          onTap: () => WorkspaceSection.rewards.open(context),
        ),
        if (familyUnavailable)
          DesignCard(
            padding: EdgeInsets.symmetric(vertical: 20, horizontal: 16),
            child: DesignLabel(context.tr('home.live_partial'), centered: true),
          )
        else if (members.hasValue)
          FamilyRewardPanel(
            workspace: workspace,
            live: true,
            leader: leader == null
                ? null
                : (name: leader.person.title, balance: leader.balance),
          )
        else if (members.hasError)
          OutlinedButton(
            onPressed: () =>
                ref.invalidate(familyHomeMembersProvider(workspace.id)),
            child: Text(context.tr('workspaces.try_again')),
          )
        else
          const Center(child: CircularProgressIndicator()),
      ],
    );
  }
}

class _NeedsAttention extends StatelessWidget {
  const _NeedsAttention({
    required this.view,
    required this.actions,
    required this.busy,
    required this.save,
  });

  final FamilyHomeView view;
  final FamilyHomeActions actions;
  final bool busy;
  final Future<void> Function(BuildContext, Future<void> Function()) save;

  @override
  Widget build(BuildContext context) {
    if (view.attentionCount == 0) {
      return DesignCard(
        padding: const EdgeInsets.symmetric(vertical: 20),
        child: DesignLabel(
          context.tr(
            view.attentionUnavailable
                ? 'family_home.attention_partial'
                : 'family_home.all_clear',
          ),
          centered: true,
        ),
      );
    }
    final date = DateFormat.MMMEd(context.locale.toString());
    return DesignCard(
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          if (view.visitor case final visitor?)
            LiveFamilyHomeRow(
              icon: TmsIcons.badge,
              color: DesignColor.teal,
              title: visitor.title,
              details: context.tr('family_home.waiting_at_gate'),
              actions: [
                for (final allow in [true, false])
                  OutlinedButton(
                    onPressed: busy
                        ? null
                        : () => save(
                            context,
                            () =>
                                actions.decideVisitor(visitor.id, allow: allow),
                          ),
                    child: Text(
                      context.tr(
                        allow ? 'family_home.let_in' : 'family_home.wait',
                      ),
                    ),
                  ),
              ],
            ),
          for (final item in view.reviews)
            LiveFamilyHomeRow(
              icon: TmsIcons.school,
              color: DesignColor.blue,
              title: item.title,
              details: item.child,
              actions: [
                OutlinedButton(
                  onPressed: busy
                      ? null
                      : () => save(context, () => actions.checkSchool(item.id)),
                  child: Text(context.tr('school.looks_good')),
                ),
              ],
            ),
          for (final bill in view.billsDue)
            LiveFamilyHomeRow(
              icon: TmsIcons.receipt,
              color: DesignColor.rose,
              title: bill.billName,
              details:
                  '${naira(context, bill.outstanding)} · ${date.format(bill.dueOn!)}',
              actions: [
                OutlinedButton(
                  onPressed: busy
                      ? null
                      : () => showBillPayment(
                          context,
                          bill,
                          (amount) => actions.payBill(bill.id, amount),
                        ),
                  child: Text(context.tr('family_home.pay')),
                ),
              ],
            ),
          for (final chore in view.overdueChores)
            LiveFamilyHomeRow(
              icon: TmsIcons.shoppingBag,
              color: DesignColor.amber,
              title: chore.title,
              details: [
                chore.person,
                date.format(chore.date!),
              ].where((value) => value.isNotEmpty).join(' · '),
              actions: [
                OutlinedButton(
                  onPressed: () =>
                      WorkspaceSection.chores.open(context, recordId: chore.id),
                  child: Text(context.tr('family_home.view')),
                ),
              ],
            ),
          if (view.hasShopping) FamilyShoppingRow(workspace: view.space),
        ],
      ),
    );
  }
}
