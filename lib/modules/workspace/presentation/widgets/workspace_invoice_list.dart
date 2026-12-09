import 'package:easy_localization/easy_localization.dart';
import '../../../../shared/widgets/tms_chip.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../../../../router/tms_routes.dart';
import '../../../../shared/design/design_widgets.dart';
import '../../../../shared/design/design_tokens.dart';
import '../../../../shared/design/tms_icons.dart';
import '../../domain/local_workspace.dart';
import '../../domain/workspace_kind.dart';
import 'workspace_record_widgets.dart';
import '../../../../shared/kit/kit.dart';
import 'workspace_ui.dart';

enum _InvoiceFilter { all, owing, overdue, paid }

bool _overdue(WorkspaceRecord r, DateTime today) =>
    r.outstanding > 0 &&
    r.date != null &&
    DateUtils.dateOnly(r.date!).isBefore(today);

class WorkspaceInvoiceList extends StatefulWidget {
  const WorkspaceInvoiceList({
    super.key,
    required this.workspace,
    required this.records,
    required this.navigation,
    required this.create,
    required this.open,
    required this.payment,
    this.pendingDocumentIds = const {},
  });
  final LocalWorkspace workspace;
  final List<WorkspaceRecord> records;
  final Widget navigation;
  final VoidCallback create;
  final ValueChanged<WorkspaceRecord> open, payment;
  final Set<String> pendingDocumentIds;
  @override
  State<WorkspaceInvoiceList> createState() => _WorkspaceInvoiceListState();
}

class _WorkspaceInvoiceListState extends State<WorkspaceInvoiceList> {
  _InvoiceFilter filter = _InvoiceFilter.all;
  @override
  Widget build(BuildContext context) {
    final today = DateUtils.dateOnly(DateTime.now());
    final visible = widget.records
        .where(
          (r) => switch (filter) {
            _InvoiceFilter.all => true,
            _InvoiceFilter.owing => r.outstanding > 0,
            _InvoiceFilter.paid => r.outstanding == 0,
            _InvoiceFilter.overdue => _overdue(r, today),
          },
        )
        .toList();
    final section = WorkspaceSection.invoices;
    return DesignPage(
      title: section.label(context),
      subtitle: workspaceName(context, widget.workspace),
      tab: TmsRoute.workspacePlan,
      navigation: widget.navigation,
      actions: [
        IconButton.filled(
          tooltip: section.addLabel(context),
          style: IconButton.styleFrom(
            backgroundColor: DesignColor.purple,
            foregroundColor: DesignColor.ink,
            minimumSize: const Size.square(44),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
          onPressed: widget.create,
          icon: const Icon(TmsIcons.add),
        ),
      ],
      children: [
        WorkspacePaymentSummary(items: widget.records, invoice: true),
        TmsChipRow(
          padding: 0,
          children: [
            for (final (f, key) in [
              (_InvoiceFilter.all, 'common.all'),
              (_InvoiceFilter.owing, 'invoices.owing'),
              (_InvoiceFilter.overdue, 'workspaces.overdue'),
              (_InvoiceFilter.paid, 'invoices.paid'),
            ])
              TmsChip(
                label: context.tr(key),
                selected: filter == f,
                onTap: () => setState(() => filter = f),
              ),
          ],
        ),
        if (visible.isNotEmpty)
          DesignSection(
            children: [
              for (final record in visible)
                _InvoiceRow(
                  key: ValueKey(record.id),
                  record: record,
                  overdue: _overdue(record, today),
                  documentPending: widget.pendingDocumentIds.contains(
                    record.id,
                  ),
                  open: () => widget.open(record),
                  payment: () => widget.payment(record),
                ),
            ],
          )
        else if (widget.records.isEmpty) ...[
          DesignLabel(context.tr('workspaces.sections.invoices.empty')),
          DesignButton(
            section.addLabel(context),
            icon: TmsIcons.add,
            onPressed: widget.create,
          ),
        ] else
          DesignLabel(context.tr('invoices.none')),
      ],
    );
  }
}

class _InvoiceRow extends StatelessWidget {
  const _InvoiceRow({
    super.key,
    required this.record,
    required this.overdue,
    required this.open,
    required this.payment,
    required this.documentPending,
  });
  final WorkspaceRecord record;
  final bool overdue;
  final bool documentPending;
  final VoidCallback open, payment;
  @override
  Widget build(BuildContext context) {
    final short = TextStyle(fontSize: 12, color: context.muted);
    final due = record.date;
    final color = record.outstanding == 0
        ? DesignColor.green
        : overdue
        ? DesignColor.rose
        : record.paid > 0
        ? DesignColor.amber
        : context.muted;
    final status = record.outstanding == 0
        ? 'invoices.paid'
        : overdue
        ? 'workspaces.overdue'
        : record.paid > 0
        ? 'invoices.part'
        : 'invoices.not_paid';
    final ratio = record.amount == 0
        ? 0.0
        : (record.paid / record.amount).clamp(0.0, 1.0);
    return InkWell(
      onTap: open,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Column(
          spacing: 10,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              spacing: 8,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        record.title,
                        style: short.copyWith(
                          fontWeight: FontWeight.bold,
                          letterSpacing: .4,
                        ),
                      ),
                      if (record.person.isNotEmpty)
                        Text(
                          record.person,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  spacing: 4,
                  children: [
                    Text(
                      invoiceAmount(context, record.amount),
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: color.withValues(alpha: .12),
                        borderRadius: BorderRadius.circular(9),
                      ),
                      child: Text(
                        context.tr(status),
                        style: TextStyle(
                          color: color,
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
            if (documentPending)
              Text(
                context.tr('individual.invoice.document_pending'),
                style: short.copyWith(color: DesignColor.amber),
              ),
            Row(
              spacing: 8,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 6,
                    children: [
                      Text(
                        [
                          if (due != null)
                            context.tr(
                              'invoices.due',
                              namedArgs: {
                                'date': DateFormat.MMMEd(
                                  context.locale.toString(),
                                ).format(due),
                              },
                            ),
                          context.tr(
                            'invoices.paid_amount',
                            namedArgs: {
                              'amount': invoiceAmount(context, record.paid),
                            },
                          ),
                        ].join(' · '),
                        style: short,
                      ),
                      TweenAnimationBuilder<double>(
                        tween: Tween(begin: 0, end: ratio),
                        duration: DesignMotion.duration(
                          context,
                          DesignMotion.object,
                        ),
                        builder: (_, v, _) => LinearProgressIndicator(
                          value: v,
                          minHeight: 5,
                          borderRadius: BorderRadius.circular(5),
                          backgroundColor: context.raised,
                          color: DesignColor.green,
                        ),
                      ),
                    ],
                  ),
                ),
                if (record.outstanding > 0)
                  KitMiniButton(
                    context.tr('invoices.payment'),
                    primary: true,
                    onPressed: payment,
                  ),
                if (overdue)
                  KitMiniButton(
                    context.tr('invoices.remind'),
                    onPressed: () async {
                      final message = context.tr(
                        'invoices.reminder',
                        namedArgs: {
                          'number': record.title,
                          'amount': workspaceAmount(
                            context,
                            record.outstanding,
                          ),
                        },
                      );
                      await Clipboard.setData(ClipboardData(text: message));
                      if (context.mounted) {
                        designToast(context, context.tr('invoices.copied'));
                      }
                    },
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
