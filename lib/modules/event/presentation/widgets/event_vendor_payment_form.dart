part of 'live_event_vendor_board.dart';

class _VendorPaymentForm extends ConsumerStatefulWidget {
  const _VendorPaymentForm({required this.workspaceId, required this.vendor});

  final String workspaceId;
  final WorkspaceRecord vendor;

  @override
  ConsumerState<_VendorPaymentForm> createState() => _VendorPaymentState();
}

class _VendorPaymentState extends ConsumerState<_VendorPaymentForm> {
  final _amount = TextEditingController();
  final _note = TextEditingController();
  Object? _error;

  @override
  void dispose() {
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _save(EventVendorBoard controller) async {
    FocusScope.of(context).unfocus();
    setState(() => _error = null);
    try {
      final kobo = await controller.pay(
        widget.vendor,
        _amount.text,
        _note.text,
      );
      if (mounted && ModalRoute.isCurrentOf(context) == true) {
        designToast(
          context,
          context.tr(
            'specials.payment_saved',
            namedArgs: {
              'amount': _money(context, kobo),
              'name': widget.vendor.title,
            },
          ),
        );
        Navigator.pop(context);
      }
    } on Exception catch (error) {
      if (mounted) setState(() => _error = error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = eventVendorBoardProvider(widget.workspaceId);
    final state = ref.watch(provider);
    final vendor = state.value?.snapshot.workspace
        .items(WorkspaceSection.vendors)
        .where((row) => row.id == widget.vendor.id)
        .firstOrNull;
    final ready =
        !state.isLoading &&
        state.asData?.value.saving == false &&
        vendor != null &&
        vendor.outstanding > 0 &&
        vendor.amount == widget.vendor.amount &&
        vendor.paid == widget.vendor.paid &&
        vendor.title == widget.vendor.title &&
        vendor.fields['stage'] == widget.vendor.fields['stage'];
    return Column(
      spacing: 12,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (state.error case final error?)
          _loadFeedback(context, error, () => ref.invalidate(provider)),
        if (_error case final error?)
          Semantics(
            liveRegion: true,
            child: DesignLabel(_errorMessage(context, error)),
          ),
        Text(widget.vendor.title),
        if (vendor != null)
          DesignLabel(
            context.tr(
              'specials.balance',
              namedArgs: {'amount': _money(context, vendor.outstanding)},
            ),
          ),
        TextField(
          controller: _amount,
          enabled: ready,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(
            labelText: context.tr('event.live.vendor_payment_amount'),
          ),
        ),
        TextField(
          controller: _note,
          enabled: ready,
          decoration: InputDecoration(
            labelText: context.tr('event.live.vendor_notes'),
          ),
        ),
        DesignButton(
          context.tr('specials.record_payment'),
          onPressed: ready ? () => _save(ref.read(provider.notifier)) : null,
        ),
      ],
    );
  }
}
