part of 'live_event_vendor_board.dart';

Future<void> _showVendorPayment(
  BuildContext context,
  String workspaceId,
  WorkspaceRecord vendor,
) => designSheet<void>(
  context,
  title: context.tr(
    'event.live.vendor_pay_title',
    namedArgs: {'name': vendor.title},
  ),
  builder: (_) => _VendorPaymentForm(workspaceId: workspaceId, vendor: vendor),
);

/// The web's payment dialog: progress against the quote, earlier payments,
/// then the amount (prefilled with what is left) and a note.
class _VendorPaymentForm extends ConsumerStatefulWidget {
  const _VendorPaymentForm({required this.workspaceId, required this.vendor});

  final String workspaceId;
  final WorkspaceRecord vendor;

  @override
  ConsumerState<_VendorPaymentForm> createState() => _VendorPaymentState();
}

class _VendorPaymentState extends ConsumerState<_VendorPaymentForm> {
  late final _amount = TextEditingController(
    text: widget.vendor.outstanding > 0
        ? _plain(widget.vendor.outstanding)
        : '',
  );
  final _note = TextEditingController();
  Object? _error;

  static String _plain(int kobo) =>
      kobo % 100 == 0 ? '${kobo ~/ 100}' : (kobo / 100).toStringAsFixed(2);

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
            'event.live.vendor_recorded',
            namedArgs: {'amount': _money(context, kobo)},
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
    final history =
        state.value?.snapshot.payments[widget.vendor.id] ??
        const <DashboardJson>[];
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
      spacing: DesignSpace.field,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (state.error case final error?)
          _loadFeedback(context, error, () => ref.invalidate(provider)),
        if (vendor != null && vendor.amount > 0)
          Text(
            context.tr(
              'event.live.vendor_paid_of',
              namedArgs: {
                'paid': _money(context, vendor.paid),
                'quote': _money(context, vendor.amount),
              },
            ),
            style: TextStyle(color: context.muted),
          ),
        if (history.isNotEmpty) _PaymentHistory(history),
        TmsTextField(
          controller: _amount,
          label: context.tr('event.live.vendor_payment_amount'),
          enabled: ready,
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
        ),
        TmsTextField(
          controller: _note,
          label: context.tr('event.live.vendor_payment_note'),
          hint: context.tr('event.live.vendor_payment_note_hint'),
          enabled: ready,
          textCapitalization: TextCapitalization.sentences,
        ),
        if (_error case final error?)
          Semantics(
            liveRegion: true,
            child: Text(
              _errorMessage(context, error),
              style: const TextStyle(color: DesignColor.red),
            ),
          ),
        TmsButton(
          label: context.tr('specials.record_payment'),
          busy: state.asData?.value.saving == true,
          onPressed: ready ? () => _save(ref.read(provider.notifier)) : null,
        ),
      ],
    );
  }
}
