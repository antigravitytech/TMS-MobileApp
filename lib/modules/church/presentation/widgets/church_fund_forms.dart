part of 'church_giving_forms.dart';

/// Creates a fund, or edits [fund]: name, what it's for, details, target
/// and a give-by day. Built-in funds keep their kind.
Future<void> showChurchFundForm(
  BuildContext context,
  String workspaceId, [
  ChurchFund? fund,
]) => designSheet<void>(
  context,
  title: context.tr(
    fund == null ? 'church.live.new_fund' : 'church.live.edit_fund',
  ),
  builder: (_) => _FundForm(workspaceId: workspaceId, fund: fund),
);

/// Adds a pledge: the fund, the members who pledged (or a name), the
/// amount and when it is due.
Future<void> showChurchPledgeForm(
  BuildContext context,
  String workspaceId,
  List<ChurchFund> funds,
) => designSheet<void>(
  context,
  title: context.tr('church.live.pledge_title'),
  builder: (_) => _PledgeForm(workspaceId: workspaceId, funds: funds),
);

/// Records a payment towards [pledge], up to what is still owed.
Future<void> showChurchPledgePayment(
  BuildContext context,
  String workspaceId,
  ChurchPledge pledge,
) => designSheet<void>(
  context,
  title: context.tr('church.live.pay_pledge'),
  builder: (_) => _PledgePayment(workspaceId: workspaceId, pledge: pledge),
);

class _FundForm extends ConsumerStatefulWidget {
  const _FundForm({required this.workspaceId, this.fund});
  final String workspaceId;
  final ChurchFund? fund;
  @override
  ConsumerState<_FundForm> createState() => _FundFormState();
}

class _FundFormState extends ChurchFormState<_FundForm> {
  @override
  String get workspaceId => widget.workspaceId;
  late final _f = widget.fund;
  late final _name = TextEditingController(text: _f?.name);
  late final _about = TextEditingController(text: _f?.description);
  late final _target = TextEditingController(
    text: _f == null || _f.target == 0 ? '' : '${churchAmount(_f.target)}',
  );
  late String _kind = churchFundKinds.contains(_f?.kind) ? _f!.kind : 'welfare';
  late DateTime? _deadline = _f?.deadline;

  @override
  void dispose() {
    for (final c in [_name, _about, _target]) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => form(
    [
      if (_f == null) DesignLabel(context.tr('church.live.fund_hint')),
      TmsTextField(
        label: context.tr('church.live.fund_name'),
        hint: context.tr('church.live.fund_name_hint'),
        controller: _name,
        enabled: !busy,
        markRequired: true,
      ),
      if (_f?.builtin != true)
        TmsFormSection(
          label: context.tr('church.live.fund_kind'),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final kind in churchFundKinds)
                TmsChip(
                  label: context.tr('church.fund_kinds.$kind'),
                  selected: kind == _kind,
                  onTap: () => setState(() => _kind = kind),
                ),
            ],
          ),
        ),
      TmsTextField(
        label: context.tr('church.live.description'),
        hint: context.tr('church.live.fund_about_hint'),
        controller: _about,
        enabled: !busy,
        minLines: 2,
        maxLines: 4,
      ),
      TmsTextField(
        label: context.tr('church.live.fund_target'),
        controller: _target,
        keyboardType: _money,
        enabled: !busy,
      ),
      TmsFormSection(
        label: context.tr('church.live.deadline'),
        child: Row(
          children: [
            Expanded(
              child: ChurchDateBox(
                date: _deadline,
                enabled: !busy,
                placeholder: context.tr('church.live.no_deadline'),
                onChanged: (day) => setState(() => _deadline = day),
              ),
            ),
            if (_deadline != null)
              IconButton(
                tooltip: context.tr('church.live.clear_date'),
                icon: const Icon(TmsIcons.close, size: 18),
                onPressed: () => setState(() => _deadline = null),
              ),
          ],
        ),
      ),
    ],
    'workspaces.save',
    () => submit(
      () => space.saveFund(
        existing: _f,
        name: _name.text,
        kind: _kind,
        target: _target.text,
        description: _about.text,
        deadline: _deadline,
      ),
      'church.live.fund_saved',
    ),
  );
}

class _PledgeForm extends ConsumerStatefulWidget {
  const _PledgeForm({required this.workspaceId, required this.funds});
  final String workspaceId;
  final List<ChurchFund> funds;
  @override
  ConsumerState<_PledgeForm> createState() => _PledgeFormState();
}

class _PledgeFormState extends ChurchFormState<_PledgeForm> {
  @override
  String get workspaceId => widget.workspaceId;
  final _name = TextEditingController();
  final _amount = TextEditingController();
  late String? _fund =
      widget.funds.where((f) => f.kind == 'project').firstOrNull?.id ??
      widget.funds.firstOrNull?.id;
  Set<String> _members = {};
  DateTime? _due;

  @override
  void dispose() {
    _name.dispose();
    _amount.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => form(
    [
      _FundChoice(
        funds: widget.funds,
        selected: _fund,
        onChanged: (id) => setState(() => _fund = id),
      ),
      TmsFormSection(
        label: context.tr('church.live.pledgers'),
        helper: context.tr('church.live.pledge_hint'),
        child: TmsMemberPicker(
          title: context.tr('church.live.pledgers'),
          people: churchPickerMembers(ref, workspaceId),
          enabled: !busy,
          selected: _members,
          onChanged: (ids) => setState(() => _members = ids),
        ),
      ),
      TmsTextField(
        label: context.tr('church.live.or_name'),
        controller: _name,
        enabled: !busy,
      ),
      TmsTextField(
        label: context.tr('church.live.pledge_amount'),
        controller: _amount,
        keyboardType: _money,
        enabled: !busy,
        markRequired: true,
      ),
      TmsFormSection(
        label: context.tr('church.live.due'),
        child: ChurchDateBox(
          date: _due,
          enabled: !busy,
          placeholder: context.tr('church.live.no_deadline'),
          onChanged: (day) => setState(() => _due = day),
        ),
      ),
    ],
    'workspaces.save',
    () => submit(
      () => space.addPledge(
        fundId: _fund ?? '',
        name: _name.text,
        amount: _amount.text,
        memberIds: _members.toList(),
        due: _due,
      ),
      'church.live.pledge_saved',
    ),
  );
}

class _PledgePayment extends ConsumerStatefulWidget {
  const _PledgePayment({required this.workspaceId, required this.pledge});
  final String workspaceId;
  final ChurchPledge pledge;
  @override
  ConsumerState<_PledgePayment> createState() => _PledgePaymentState();
}

class _PledgePaymentState extends ChurchFormState<_PledgePayment> {
  @override
  String get workspaceId => widget.workspaceId;
  late final _amount = TextEditingController(
    text: '${churchAmount(widget.pledge.outstanding)}',
  );

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => form(
    [
      DesignLabel(
        context.tr(
          'church.live.still_owed',
          namedArgs: {
            'amount': workspaceAmount(context, widget.pledge.outstanding),
          },
        ),
      ),
      TmsTextField(
        label: context.tr('church.live.amount'),
        controller: _amount,
        keyboardType: _money,
        enabled: !busy,
        autofocus: true,
      ),
    ],
    'church.record',
    () => submit(() async {
      final kobo = parseWorkspaceAmount(_amount.text);
      if (kobo == null || kobo <= 0) throw ChurchInputError.amount;
      await space.payPledge(widget.pledge, kobo);
    }, 'church.live.payment_saved'),
  );
}
