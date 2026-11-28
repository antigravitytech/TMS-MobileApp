part of 'church_giving.dart';

/// Record a gift: fund, amount, method and whether it is anonymous.
Future<void> showGivingSheet(
  BuildContext context,
  ChurchView view,
  ChurchController? actions, [
  GiftSaver? save,
]) => designSheet<void>(
  context,
  title: context.tr('church.record_giving'),
  builder: (_) => _GivingForm(view: view, actions: actions, save: save),
);

class _GivingForm extends ConsumerStatefulWidget {
  const _GivingForm({required this.view, this.actions, this.save});
  final ChurchView view;
  final ChurchController? actions;
  final GiftSaver? save;
  @override
  ConsumerState<_GivingForm> createState() => _GivingFormState();
}

class _GivingFormState extends ConsumerState<_GivingForm> {
  final _amount = TextEditingController();
  late WorkspaceRecord fund = widget.view.funds.firstWhere(
    (f) => f.fields['kind'] == 'offerings',
    orElse: () => widget.view.funds.first,
  );
  String method = giftMethods.first;
  bool anonymous = false;
  String? _error;

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (widget.save case final save?) {
      setState(() => _error = null);
      final failure = await save(fund, _amount.text, method, anonymous);
      if (!mounted) return;
      if (failure != null) return setState(() => _error = failure);
      designToast(
        context,
        context.tr(
          'church.gift_saved',
          namedArgs: {'amount': _amount.text.trim(), 'fund': fund.title},
        ),
      );
      Navigator.pop(context);
      return;
    }
    final preview = ref.read(workspacePreviewProvider);
    final naira = int.tryParse(_amount.text.replaceAll(RegExp('[^0-9]'), ''));
    final kobo = (naira == null || naira == 0 ? 20000 : naira) * 100;
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    final done = context.tr(
      'church.gift_saved',
      namedArgs: {'amount': nairaOf(context, kobo), 'fund': fund.title},
    );
    final failed = context.tr('workspaces.try_again');
    final ok = await widget.actions!.recordGift(
      fund,
      kobo: kobo,
      method: method,
      giver: anonymous ? '' : '${preview.firstName} ${preview.lastName}',
    );
    if (!mounted) return;
    navigator.pop();
    messenger.showSnackBar(
      SnackBar(
        content: Text(ok ? done : failed),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext c) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final f in widget.view.funds)
            KitChip(
              label: f.title.split(' — ').first,
              selected: f.id == fund.id,
              onTap: () => setState(() => fund = f),
            ),
        ],
      ),
      const SizedBox(height: 14),
      if (_error case final error?) ...[
        Semantics(liveRegion: true, child: DesignLabel(error)),
        const SizedBox(height: 8),
      ],
      KitInput(
        controller: _amount,
        hint: c.tr('church.amount_hint'),
        keyboardType: TextInputType.number,
      ),
      const SizedBox(height: 12),
      KitSegment<String>(
        values: giftMethods,
        selected: method,
        label: (m) => c.tr('church.methods.$m'),
        onChanged: (m) => setState(() => method = m),
      ),
      const SizedBox(height: 6),
      SwitchListTile.adaptive(
        contentPadding: EdgeInsets.zero,
        value: anonymous,
        activeTrackColor: DesignColor.purple,
        title: Text(
          c.tr('church.anonymous'),
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
        ),
        onChanged: (v) => setState(() => anonymous = v),
      ),
      const SizedBox(height: 10),
      DesignButton(c.tr('church.record'), onPressed: _save),
    ],
  );
}

String nairaOf(BuildContext c, int kobo) => naira(c, kobo);
