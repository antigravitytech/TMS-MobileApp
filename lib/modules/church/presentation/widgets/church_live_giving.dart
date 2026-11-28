part of '../live_church_screen.dart';

/// Under the gifts: pledges for everyone, and pledge and fund management
/// for managers.
class _LiveGivingFooter extends ConsumerWidget {
  const _LiveGivingFooter({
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
    final controller = ref.read(churchServicesProvider(workspaceId).notifier);
    Widget heading(String key) => Padding(
      padding: const EdgeInsets.fromLTRB(0, 22, 0, 10),
      child: Text(
        context.tr(key).toUpperCase(),
        style: const TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w600,
          letterSpacing: 1,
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
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 4,
                children: [
                  Text(
                    pledge.name.isEmpty
                        ? context.tr('church.anonymous')
                        : pledge.name,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  DesignLabel(
                    context.tr(
                      'church.live.pledge_line',
                      namedArgs: {
                        'fund': funds[pledge.fundId]?.name ?? '',
                        'paid': nairaOf(context, pledge.paid),
                        'amount': nairaOf(context, pledge.amount),
                      },
                    ),
                  ),
                  LinearProgressIndicator(
                    value: pledge.amount == 0
                        ? 0
                        : pledge.paid.clamp(0, pledge.amount) / pledge.amount,
                  ),
                  if (manage && pledge.outstanding > 0)
                    TextButton(
                      onPressed: busy
                          ? null
                          : () => _payPledge(context, controller, pledge),
                      child: Text(context.tr('church.live.pay_pledge')),
                    ),
                ],
              ),
            ),
          ),
        if (manage) ...[
          OutlinedButton(
            onPressed: busy || funds.isEmpty
                ? null
                : () => _showPledgeForm(context, workspaceId, snapshot.funds),
            child: Text(context.tr('church.live.add_pledge')),
          ),
          heading('church.live.manage_funds'),
          for (final fund in snapshot.funds)
            ListTile(
              key: ValueKey(fund.id),
              contentPadding: EdgeInsets.zero,
              title: Text(fund.name),
              subtitle: fund.target > 0
                  ? Text(
                      context
                          .tr(
                            'church.of_target',
                            namedArgs: {
                              'target': nairaOf(context, fund.target),
                            },
                          )
                          .trim(),
                    )
                  : null,
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    tooltip: context.tr('church.live.edit_fund'),
                    icon: const Icon(TmsIcons.edit, size: 17),
                    onPressed: busy
                        ? null
                        : () => _showFundForm(context, workspaceId, fund),
                  ),
                  if (!fund.builtin)
                    IconButton(
                      tooltip: context.tr('workspaces.remove'),
                      icon: const Icon(TmsIcons.delete, size: 17),
                      onPressed: busy
                          ? null
                          : () => _confirmAnd(
                              context,
                              fund.name,
                              () => controller.deleteFund(fund),
                            ),
                    ),
                ],
              ),
            ),
          OutlinedButton(
            onPressed: busy
                ? null
                : () => _showFundForm(context, workspaceId, null),
            child: Text(context.tr('church.live.add_fund')),
          ),
        ],
      ],
    );
  }
}

Future<void> _confirmAnd(
  BuildContext context,
  String title,
  Future<void> Function() action,
) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialog) => AlertDialog(
      title: Text(dialog.tr('workspaces.remove')),
      content: Text(
        dialog.tr('workspaces.remove_prompt', namedArgs: {'title': title}),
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
    await action();
  } on Exception catch (error) {
    if (context.mounted) designToast(context, _churchError(context, error));
  }
}

Future<void> _payPledge(
  BuildContext context,
  ChurchSpace controller,
  ChurchPledge pledge,
) async {
  final paid = await showDialog<bool>(
    context: context,
    builder: (dialog) => AlertDialog(
      title: Text(dialog.tr('church.live.pay_pledge')),
      content: Text(
        dialog.tr(
          'church.live.pay_outstanding',
          namedArgs: {'amount': nairaOf(dialog, pledge.outstanding)},
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialog, false),
          child: Text(dialog.tr('workspaces.cancel')),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(dialog, true),
          child: Text(dialog.tr('church.record')),
        ),
      ],
    ),
  );
  if (paid != true || !context.mounted) return;
  try {
    await controller.payPledge(pledge, pledge.outstanding);
  } on Exception catch (error) {
    if (context.mounted) designToast(context, _churchError(context, error));
  }
}

Future<void> _showFundForm(
  BuildContext context,
  String workspaceId,
  ChurchFund? fund,
) => designSheet<void>(
  context,
  title: context.tr(
    fund == null ? 'church.live.add_fund' : 'church.live.edit_fund',
  ),
  builder: (_) => _ChurchFieldsForm(
    workspaceId: workspaceId,
    fields: [
      ('church.live.fund_name', fund?.name ?? '', TextInputType.text),
      (
        'church.live.fund_target',
        fund == null || fund.target == 0 ? '' : '${churchAmount(fund.target)}',
        const TextInputType.numberWithOptions(decimal: true),
      ),
      ('church.live.description', fund?.description ?? '', TextInputType.text),
    ],
    save: (space, values, [_]) => space.saveFund(
      existing: fund,
      name: values[0],
      target: values[1],
      description: values[2],
    ),
  ),
);

Future<void> _showPledgeForm(
  BuildContext context,
  String workspaceId,
  List<ChurchFund> funds,
) => designSheet<void>(
  context,
  title: context.tr('church.live.add_pledge'),
  builder: (_) => _ChurchFieldsForm(
    workspaceId: workspaceId,
    funds: funds,
    fields: const [
      ('church.live.pledger', '', TextInputType.name),
      (
        'church.live.pledge_amount',
        '',
        TextInputType.numberWithOptions(decimal: true),
      ),
    ],
    save: (space, values, [fundId]) =>
        space.addPledge(fundId: fundId!, name: values[0], amount: values[1]),
  ),
);

/// Text fields (and, with [funds], a fund picker) saved through the
/// Church controller. [save] receives the field values and the fund ID.
class _ChurchFieldsForm extends ConsumerStatefulWidget {
  const _ChurchFieldsForm({
    required this.workspaceId,
    required this.fields,
    required this.save,
    this.funds = const [],
  });

  final String workspaceId;
  final List<(String, String, TextInputType)> fields;
  final List<ChurchFund> funds;
  final Future<void> Function(ChurchSpace, List<String>, [String?]) save;

  @override
  ConsumerState<_ChurchFieldsForm> createState() => _ChurchFieldsFormState();
}

class _ChurchFieldsFormState extends ConsumerState<_ChurchFieldsForm> {
  late final _controllers = [
    for (final (_, value, _) in widget.fields)
      TextEditingController(text: value),
  ];
  late String? _fund = widget.funds.firstOrNull?.id;
  Object? _error;

  @override
  void dispose() {
    for (final c in _controllers) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    setState(() => _error = null);
    try {
      await widget.save(
        ref.read(churchServicesProvider(widget.workspaceId).notifier),
        [for (final c in _controllers) c.text],
        _fund,
      );
      if (mounted) Navigator.pop(context);
    } on Exception catch (error) {
      if (mounted) setState(() => _error = error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final busy =
        ref.watch(churchServicesProvider(widget.workspaceId)).value?.saving ==
        true;
    return Column(
      spacing: 12,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_error case final error?)
          Semantics(
            liveRegion: true,
            child: DesignLabel(_churchError(context, error)),
          ),
        if (widget.funds.isNotEmpty)
          DropdownButtonFormField<String>(
            initialValue: _fund,
            decoration: InputDecoration(labelText: context.tr('church.funds')),
            items: [
              for (final f in widget.funds)
                DropdownMenuItem(value: f.id, child: Text(f.name)),
            ],
            onChanged: busy ? null : (id) => setState(() => _fund = id),
          ),
        for (final (i, (label, _, keyboard)) in widget.fields.indexed)
          TextField(
            controller: _controllers[i],
            enabled: !busy,
            keyboardType: keyboard,
            decoration: InputDecoration(labelText: context.tr(label)),
          ),
        FilledButton(
          onPressed: busy ? null : _save,
          child: Text(context.tr('workspaces.save')),
        ),
      ],
    );
  }
}
