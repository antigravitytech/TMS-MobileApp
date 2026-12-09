import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import '../../../../shared/design/design_tokens.dart';
import '../../../../shared/design/design_widgets.dart';
import '../../../bills/presentation/widgets/bills_widgets.dart' show naira;
import '../../../specials/presentation/widgets/special_widgets.dart';
import '../../../workspace/domain/local_workspace.dart';
import '../../../../shared/kit/kit.dart';
import '../../../../shared/kit/kit_visuals.dart';
import '../../application/event_controller.dart';
import '../../application/event_vendor_board.dart';

class EventVendors extends StatelessWidget {
  const EventVendors({
    super.key,
    required this.view,
    this.actions,
    this.onAdd,
    this.onEdit,
    this.onPay,
    this.busy = false,
  });
  final EventView view;
  final EventController? actions;
  final VoidCallback? onAdd;
  final ValueChanged<WorkspaceRecord>? onEdit, onPay;
  final bool busy;

  String _stage(WorkspaceRecord vendor) {
    if (!view.live) return vendor.vendorStage;
    final status = vendor.fields['stage'];
    return eventVendorStatuses.contains(status) ? status! : 'enquiry';
  }

  @override
  Widget build(BuildContext c) => ListView(
    physics: const AlwaysScrollableScrollPhysics(),
    padding: const EdgeInsets.fromLTRB(20, 14, 20, 110),
    children: [
      DesignEntrance(
        child: SpecialMoneyHero(
          label: c.tr('event.budget'),
          amount: naira(c, view.space.eventBudget),
          trio: [
            (c.tr('event.committed'), specialMoney(c, view.committed)),
            (c.tr('event.paid'), _vendorAmount(c, view.paid, view.live)),
            (
              c.tr('event.to_pay'),
              _vendorAmount(c, view.vendorBalance, view.live),
            ),
          ],
        ),
      ),
      const SizedBox(height: 14),
      if (onAdd case final add?) ...[
        DesignButton(
          c.tr('event.live.vendor_add'),
          onPressed: busy ? null : add,
        ),
        const SizedBox(height: 12),
        if (view.vendors.isEmpty) const SpecialEmpty('vendors'),
      ],
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        clipBehavior: Clip.none,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 12,
          children: [
            for (final stage in view.live ? eventVendorStatuses : vendorStages)
              SizedBox(
                width: 250,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 8,
                  children: [
                    Row(
                      spacing: 8,
                      children: [
                        Expanded(
                          child: Text(
                            c
                                .tr(
                                  view.live && stage == 'paid'
                                      ? 'event.paid'
                                      : 'event.vendor_stages.$stage',
                                )
                                .toUpperCase(),
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              letterSpacing: .7,
                              color: c.muted,
                            ),
                          ),
                        ),
                        KitCount(
                          view.vendors.where((v) => _stage(v) == stage).length,
                        ),
                      ],
                    ),
                    for (final v in view.vendors.where(
                      (v) => _stage(v) == stage,
                    ))
                      _VendorCard(
                        key: ValueKey(v.id),
                        vendor: v,
                        actions: actions,
                        live: view.live,
                        busy: busy,
                        onEdit: onEdit == null ? null : () => onEdit!(v),
                        onPay: onPay == null ? null : () => onPay!(v),
                      ),
                  ],
                ),
              ),
          ],
        ),
      ),
    ],
  );
}

class _VendorCard extends StatelessWidget {
  const _VendorCard({
    super.key,
    required this.vendor,
    required this.actions,
    required this.live,
    required this.busy,
    this.onEdit,
    this.onPay,
  });
  final WorkspaceRecord vendor;
  final EventController? actions;
  final bool live, busy;
  final VoidCallback? onEdit, onPay;
  @override
  Widget build(BuildContext c) {
    final v = vendor;
    final category = v.fields['category'];
    final note = v.paid >= v.amount && v.amount > 0
        ? c.tr('event.paid_full')
        : v.notes.isNotEmpty
        ? v.notes
        : v.date == null
        ? ''
        : c.tr(
            'event.next_payment',
            namedArgs: {
              'date': DateFormat.MMMEd(c.locale.toString()).format(v.date!),
            },
          );
    return KitCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            v.title,
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
          ),
          Text(
            live
                ? c.tr(
                    'event.vendor_categories.${eventVendorCategories.contains(category) ? category : 'other'}',
                  )
                : v.fields['vendorCategory'] ?? '',
            style: TextStyle(fontSize: 12, color: c.muted),
          ),
          const SizedBox(height: 8),
          Text.rich(
            TextSpan(
              text: _vendorAmount(c, v.paid, live),
              style: const TextStyle(fontWeight: FontWeight.w700),
              children: [
                TextSpan(
                  text:
                      ' / ${v.amount == 0 ? c.tr('event.no_quote') : _vendorAmount(c, v.amount, live)}',
                  style: TextStyle(fontWeight: FontWeight.w400, color: c.muted),
                ),
              ],
            ),
            style: const TextStyle(fontSize: 12),
          ),
          const SizedBox(height: 6),
          KitBar(
            value: v.amount == 0 ? 0 : v.paid / v.amount,
            color: KitColor.done,
          ),
          if (note.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(note, style: TextStyle(fontSize: 12, color: c.muted)),
          ],
          if (v.outstanding > 0 &&
              (!live || v.fields['stage'] != 'cancelled')) ...[
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: KitMiniButton(
                c.tr('specials.record_payment'),
                primary: true,
                onPressed: busy
                    ? null
                    : onPay ??
                          () async {
                            final kobo = await actions?.payVendor(v);
                            if (!c.mounted) return;
                            designToast(
                              c,
                              kobo == null
                                  ? c.tr('workspaces.try_again')
                                  : c.tr(
                                      'event.vendor_paid',
                                      namedArgs: {
                                        'amount': naira(c, kobo),
                                        'name': v.title,
                                      },
                                    ),
                            );
                          },
              ),
            ),
          ],
          if (onEdit != null)
            TextButton(
              onPressed: busy ? null : onEdit,
              child: Text(c.tr('event.live.vendor_details')),
            ),
        ],
      ),
    );
  }
}

String _vendorAmount(BuildContext context, int kobo, bool live) =>
    live && kobo % 100 != 0
    ? NumberFormat.currency(
        locale: context.locale.toString(),
        symbol: '₦',
        decimalDigits: 2,
      ).format(kobo / 100)
    : naira(context, kobo);
