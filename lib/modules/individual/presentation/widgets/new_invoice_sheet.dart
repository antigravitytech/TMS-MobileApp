import 'package:easy_localization/easy_localization.dart';
import '../../../../shared/widgets/tms_chip.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/config/environment.dart';
import '../../../../shared/design/design_tokens.dart';
import '../../../../shared/design/design_widgets.dart';
import '../../../../shared/kit/kit_controls.dart';
import '../../../../shared/kit/kit.dart';
import '../../application/individual_space.dart';
import '../../application/invoice_recovery.dart';
import '../../application/new_invoice.dart';
import 'invoice_document_recovery_card.dart';

/// The prototype's New invoice sheet: pick a client, type an amount or
/// take it from tracked time, then create and send.
Future<void> showNewInvoiceSheet(BuildContext context, String workspaceId) =>
    designSheet<void>(
      context,
      title: '',
      builder: (_) => _NewInvoiceForm(workspaceId),
    );

class _NewInvoiceForm extends ConsumerStatefulWidget {
  const _NewInvoiceForm(this.workspaceId);
  final String workspaceId;
  @override
  ConsumerState<_NewInvoiceForm> createState() => _NewInvoiceFormState();
}

class _NewInvoiceFormState extends ConsumerState<_NewInvoiceForm> {
  final _amount = TextEditingController();
  final _name = TextEditingController();
  String? _client;
  bool _saving = false;
  bool _createAnother = false;
  InvoiceDocumentPending? _pending;

  NewInvoice get _invoices => ref.read(newInvoiceProvider(widget.workspaceId));

  @override
  void dispose() {
    _amount.dispose();
    _name.dispose();
    super.dispose();
  }

  String _naira(int kobo) => NumberFormat.currency(
    locale: context.locale.toString(),
    symbol: '₦',
    decimalDigits: 0,
  ).format(kobo / 100);

  void _closeRecovered() {
    if (mounted && ModalRoute.of(context)?.isCurrent == true) {
      Navigator.pop(context);
    }
  }

  Future<void> _create(String client) async {
    if (_saving) return;
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    final naira = int.tryParse(_amount.text.replaceAll(RegExp(r'\D'), ''));
    final kobo = naira == null ? _invoices.fromTime : naira * 100;
    if (kobo <= 0) {
      return designToast(context, context.tr('individual.invoice.need_amount'));
    }
    final live = ref.read(environmentProvider).isLive;
    setState(() => _saving = true);
    try {
      final number = await _invoices.create(client, kobo);
      if (!mounted || number == null) return;
      final message = context.tr(
        live ? 'individual.invoice.created' : 'individual.invoice.sent',
        namedArgs: {'number': number, 'client': client},
      );
      navigator.pop();
      messenger.showSnackBar(
        SnackBar(behavior: SnackBarBehavior.floating, content: Text(message)),
      );
    } on InvoiceDocumentPending catch (pending) {
      if (mounted) setState(() => _pending = pending);
    } on Exception catch (error) {
      if (mounted) designToast(context, invoiceRecoveryError(context, error));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext c) {
    final live = ref.watch(environmentProvider).isLive;
    // Keeps the shared space loaded while the sheet is open.
    final provider = individualSpaceProvider(widget.workspaceId);
    final space = ref.watch(provider);
    if (live && !space.hasValue) {
      return space.hasError
          ? DesignButton(
              c.tr('workspaces.try_again'),
              onPressed: () => ref.invalidate(provider),
            )
          : const Center(child: CircularProgressIndicator());
    }
    if (_pending case final pending?) {
      return InvoiceDocumentRecoveryCard(
        workspaceId: widget.workspaceId,
        record: pending.record,
        stored: pending.stored,
        onSaved: _closeRecovered,
      );
    }
    if (live && !_createAnother) {
      final pending = ref.watch(invoiceRecoveryProvider(widget.workspaceId));
      final records = [
        for (final row in space.value?.records ?? const [])
          if (pending.value?.containsKey(row.id) == true) row,
      ];
      if (records.isNotEmpty && !_saving) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 12,
          children: [
            for (final record in records)
              InvoiceDocumentRecoveryCard(
                workspaceId: widget.workspaceId,
                record: record,
                onSaved: _closeRecovered,
              ),
            DesignButton(
              c.tr('individual.invoice.create_another'),
              secondary: true,
              onPressed: () => setState(() => _createAnother = true),
            ),
          ],
        );
      }
      if (pending.isLoading && !pending.hasValue) {
        return const Center(child: CircularProgressIndicator());
      }
    }
    final clients = _invoices.clients;
    final client = clients.isEmpty
        ? _name.text.trim()
        : _client ?? clients.first;
    final fromTime = _invoices.fromTime;
    final label = TextStyle(
      fontSize: 13,
      fontWeight: FontWeight.w600,
      color: c.muted,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          c.tr('individual.invoice.title'),
          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 14),
        Text(c.tr('individual.invoice.client'), style: label),
        const SizedBox(height: 8),
        if (clients.isEmpty)
          KitInput(
            controller: _name,
            hint: c.tr('individual.invoice.client_hint'),
            onChanged: (_) => setState(() {}),
          )
        else
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final name in clients)
                TmsChip(
                  label: name,
                  selected: name == client,
                  onTap: () => setState(() => _client = name),
                ),
            ],
          ),
        const SizedBox(height: 14),
        Row(
          spacing: 10,
          children: [
            Expanded(
              child: KitInput(
                controller: _amount,
                hint: c.tr('individual.invoice.amount'),
                keyboardType: TextInputType.number,
              ),
            ),
            if (fromTime > 0)
              SizedBox(
                height: 54,
                child: KitMiniButton(
                  c.tr(
                    'individual.invoice.from_time',
                    namedArgs: {'amount': _naira(fromTime)},
                  ),
                  onPressed: () {
                    HapticFeedback.selectionClick();
                    _amount.text = NumberFormat.decimalPattern(
                      c.locale.toString(),
                    ).format(fromTime ~/ 100);
                  },
                ),
              ),
          ],
        ),
        const SizedBox(height: 18),
        DesignButton(
          c.tr(
            live
                ? 'individual.invoice.create_live'
                : 'individual.invoice.create',
          ),
          onPressed: client.isEmpty || _saving ? null : () => _create(client),
        ),
      ],
    );
  }
}
