import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/design/design_tokens.dart';
import '../../../../shared/design/design_widgets.dart';
import '../../../../shared/design/tms_icons.dart';
import '../../../../shared/kit/kit.dart';
import '../../../../shared/kit/kit_visuals.dart';
import '../../../workspace/presentation/widgets/workspace_ui.dart'
    show workspaceAmount;
import '../../application/church_services.dart';
import '../../data/church_repository.dart';
import '../../domain/church_giving.dart';
import 'church_feedback.dart';
import 'church_giving_forms.dart';

/// Under the gifts: pledges for everyone, with payments, new pledges and
/// fund management for those who run the church.
class ChurchLiveGivingFooter extends ConsumerWidget {
  const ChurchLiveGivingFooter({
    super.key,
    required this.workspaceId,
    required this.snapshot,
    required this.busy,
  });

  final String workspaceId;
  final ChurchSnapshot snapshot;
  final bool busy;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final manage = snapshot.canManage;
    final funds = {for (final f in snapshot.funds) f.id: f};
    final names = {
      for (final m in churchPickerMembers(ref, workspaceId)) m.id: m.name,
    };
    final locale = context.locale.toString();
    final space = ref.read(churchServicesProvider(workspaceId).notifier);
    Widget heading(String key) => Padding(
      padding: const EdgeInsets.fromLTRB(0, 22, 0, 10),
      child: Text(
        context.tr(key).toUpperCase(),
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w600,
          letterSpacing: 1,
          color: context.muted,
        ),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        heading('church.live.pledges'),
        if (snapshot.pledges.isEmpty)
          DesignLabel(context.tr('church.live.no_pledges')),
        for (final pledge in snapshot.pledges)
          Padding(
            key: ValueKey(pledge.id),
            padding: const EdgeInsets.only(bottom: 8),
            child: KitCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 6,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          [
                            if (pledge.name.isNotEmpty) pledge.name,
                            for (final id in pledge.memberIds) ?names[id],
                          ].join(', ').ifEmpty(context.tr('church.anonymous')),
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ),
                      if (pledge.outstanding == 0)
                        KitStatus(
                          context.tr('church.live.fulfilled'),
                          KitColor.done,
                        ),
                    ],
                  ),
                  DesignLabel(
                    [
                      context.tr(
                        'church.live.pledge_line',
                        namedArgs: {
                          'fund': funds[pledge.fundId]?.name ?? '',
                          'paid': workspaceAmount(context, pledge.paid),
                          'amount': workspaceAmount(context, pledge.amount),
                        },
                      ),
                      if (pledge.due case final due?)
                        context.tr(
                          'church.live.due_by',
                          namedArgs: {
                            'date': DateFormat.MMMd(locale).format(due),
                          },
                        ),
                    ].join(' · '),
                  ),
                  KitBar(
                    value: pledge.amount == 0
                        ? 0
                        : pledge.paid.clamp(0, pledge.amount) / pledge.amount,
                    color: DesignColor.teal,
                  ),
                  if (manage && pledge.outstanding > 0)
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: TextButton(
                        onPressed: busy
                            ? null
                            : () => showChurchPledgePayment(
                                context,
                                workspaceId,
                                pledge,
                              ),
                        child: Text(context.tr('church.live.pay_pledge')),
                      ),
                    ),
                ],
              ),
            ),
          ),
        if (manage) ...[
          const SizedBox(height: 4),
          DesignButton(
            context.tr('church.live.add_pledge'),
            secondary: true,
            onPressed: busy || funds.isEmpty
                ? null
                : () => showChurchPledgeForm(
                    context,
                    workspaceId,
                    snapshot.funds,
                  ),
          ),
          heading('church.live.manage_funds'),
          KitList(
            children: [
              for (final fund in snapshot.funds)
                _FundRow(
                  key: ValueKey(fund.id),
                  fund: fund,
                  busy: busy,
                  onEdit: () => showChurchFundForm(context, workspaceId, fund),
                  onRemove: fund.builtin
                      ? null
                      : () => confirmChurchRemove(
                          context,
                          fund.name,
                          () => space.deleteFund(fund),
                        ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          DesignButton(
            context.tr('church.live.new_fund'),
            secondary: true,
            onPressed: busy
                ? null
                : () => showChurchFundForm(context, workspaceId),
          ),
        ],
      ],
    );
  }
}

class _FundRow extends StatelessWidget {
  const _FundRow({
    super.key,
    required this.fund,
    required this.busy,
    required this.onEdit,
    this.onRemove,
  });
  final ChurchFund fund;
  final bool busy;
  final VoidCallback onEdit;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 6, 6, 6),
    child: Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                fund.name,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              Text(
                [
                  context.tr(
                    'church.fund_kinds.${switch (fund.kind) {
                      'tithe' => 'tithes',
                      'offering' => 'offerings',
                      final kind => kind,
                    }}',
                  ),
                  if (fund.target > 0)
                    context.tr(
                      'church.live.target',
                      namedArgs: {
                        'target': workspaceAmount(context, fund.target),
                      },
                    ),
                  if (fund.deadline case final deadline?)
                    context.tr(
                      'church.live.due_by',
                      namedArgs: {
                        'date': DateFormat.MMMd(
                          context.locale.toString(),
                        ).format(deadline),
                      },
                    ),
                ].join(' · '),
                style: TextStyle(fontSize: 12, color: context.muted),
              ),
            ],
          ),
        ),
        IconButton(
          tooltip: context.tr('church.live.edit_fund'),
          icon: const Icon(TmsIcons.edit, size: 18),
          onPressed: busy ? null : onEdit,
        ),
        if (onRemove case final remove?)
          IconButton(
            tooltip: context.tr('workspaces.remove'),
            icon: const Icon(TmsIcons.delete, size: 18),
            onPressed: busy ? null : remove,
          ),
      ],
    ),
  );
}

extension on String {
  String ifEmpty(String fallback) => isEmpty ? fallback : this;
}
