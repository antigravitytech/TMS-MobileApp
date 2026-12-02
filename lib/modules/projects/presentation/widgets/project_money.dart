part of '../project_detail_screen.dart';

class _Figure extends StatelessWidget {
  const _Figure(this.label, this.value, {this.hint, this.color});
  final String label, value;
  final String? hint;
  final Color? color;
  @override
  Widget build(BuildContext context) => DesignCard(
    padding: const EdgeInsets.all(13),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 3,
      children: [
        Text(label, style: TextStyle(fontSize: 12, color: context.muted)),
        Text(
          value,
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: color,
          ),
        ),
        if (hint != null)
          Text(hint!, style: TextStyle(fontSize: 11, color: context.muted)),
      ],
    ),
  );
}

/// Two figures side by side.
Widget _pair(Widget a, Widget b) => Row(
  crossAxisAlignment: CrossAxisAlignment.start,
  spacing: 10,
  children: [
    Expanded(child: a),
    Expanded(child: b),
  ],
);

class _Money extends ConsumerWidget {
  const _Money({required this.project, this.commercial = false});
  final ProjectDetail project;

  /// Adds revenue and margin, as the Advanced Commercials tab does.
  final bool commercial;

  Future<void> _add(BuildContext context, WidgetRef ref, EntryKind kind) async {
    final label = TextEditingController();
    final amount = TextEditingController();
    final supplier = TextEditingController();
    String? error;
    await designSheet<void>(
      context,
      title: context.tr(
        kind == EntryKind.actual
            ? 'project.ctl.add_expense'
            : 'project.ctl.add_commitment',
      ),
      builder: (sheet) => StatefulBuilder(
        builder: (sheet, update) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: DesignSpace.field,
          children: [
            TmsTextField(
              label: context.tr('project.ctl.entry_label'),
              hint: context.tr('project.ctl.entry_label_hint'),
              controller: label,
              errorText: error,
            ),
            TmsTextField(
              label: context.tr('project.ctl.entry_amount'),
              controller: amount,
              keyboardType: TextInputType.number,
            ),
            TmsTextField(
              label: context.tr('project.ctl.entry_supplier'),
              controller: supplier,
            ),
            DesignButton(
              context.tr('project.add'),
              onPressed: () {
                final value =
                    double.tryParse(amount.text.replaceAll(',', '').trim()) ??
                    0;
                if (label.text.trim().isEmpty || value <= 0) {
                  return update(
                    () => error = context.tr('project.ctl.entry_error'),
                  );
                }
                Navigator.pop(sheet);
                saveProjectChange(
                  context,
                  ref,
                  project,
                  (q, now) => q.addEntry(
                    BudgetEntry(
                      id: 'e${now.microsecondsSinceEpoch}',
                      kind: kind,
                      amount: value,
                      label: label.text.trim(),
                      supplier: supplier.text.trim(),
                      at: now,
                    ),
                    now,
                  ),
                  context.tr('project.ctl.entry_added'),
                );
              },
            ),
          ],
        ),
      ),
    );
    label.dispose();
    amount.dispose();
    supplier.dispose();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = project;
    final m = money(p);
    String t(String key) => context.tr('project.ctl.$key');
    final pct = (m.exposure * 100).round();
    final revenue = p.controls.revenue;
    double paidOn(String id) => p.controls.entries
        .where((e) => e.consumes == id)
        .fold(0, (n, e) => n + e.amount);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 10,
      children: [
        if (m.budget <= 0) DesignLabel(t('no_budget')),
        _pair(
          _Figure(t('budget'), naira(context, m.budget)),
          _Figure(
            t('actual'),
            naira(context, m.actual),
            hint: t('actual_hint'),
          ),
        ),
        _pair(
          _Figure(
            t('commitments'),
            naira(context, m.commitments),
            hint: t('commitments_hint'),
          ),
          _Figure(
            t('remaining'),
            naira(context, m.remaining),
            hint: t('remaining_hint'),
          ),
        ),
        _pair(
          _Figure(
            t('forecast'),
            naira(context, m.forecast),
            hint: t('forecast_hint'),
          ),
          _Figure(
            t('available'),
            naira(context, m.available),
            hint: t('available_hint'),
          ),
        ),
        _Figure(
          t('exposure'),
          '$pct%',
          hint: t('exposure_hint'),
          color: pct >= 100
              ? DesignColor.red
              : pct >= 80
              ? DesignColor.amber
              : DesignColor.green,
        ),
        if (commercial && revenue != null)
          _pair(
            _Figure(t('revenue'), naira(context, revenue)),
            _Figure(
              t('margin'),
              naira(context, revenue - m.forecast),
              hint:
                  '${t('margin_pct')} ${((revenue - m.forecast) / revenue * 100).toStringAsFixed(1)}%',
            ),
          ),
        DesignTitle(t('entries')),
        if (p.canManage && !p.closed)
          Row(
            spacing: 8,
            children: [
              Expanded(
                child: KitMiniButton(
                  t('add_expense'),
                  primary: true,
                  onPressed: () => _add(context, ref, EntryKind.actual),
                ),
              ),
              Expanded(
                child: KitMiniButton(
                  t('add_commitment'),
                  onPressed: () => _add(context, ref, EntryKind.commitment),
                ),
              ),
            ],
          ),
        DesignSection(
          children: [
            for (final e in p.controls.entries.reversed)
              DesignTile(
                icon: e.kind == EntryKind.actual
                    ? TmsIcons.receipt
                    : TmsIcons.card,
                color: e.kind == EntryKind.actual
                    ? DesignColor.green
                    : DesignColor.amber,
                title: e.label,
                subtitle: [
                  context.tr('project.ctl.entry_kind.${e.kind.name}'),
                  if (e.supplier.isNotEmpty) e.supplier,
                  if (e.kind == EntryKind.commitment)
                    context.tr(
                      'project.ctl.invoiced',
                      namedArgs: {
                        'paid': naira(context, paidOn(e.id)),
                        'left': naira(
                          context,
                          (e.amount - paidOn(e.id)).clamp(0, e.amount),
                        ),
                      },
                    ),
                ].join(' · '),
                trailing: Text(
                  naira(context, e.amount),
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

/// Earned value against the approved cost baseline.
class _EarnedValueCard extends StatelessWidget {
  const _EarnedValueCard({required this.project});
  final ProjectDetail project;
  @override
  Widget build(BuildContext context) {
    final ev = earnedValue(project, DateTime.now());
    String t(String key) => context.tr('project.ctl.$key');
    if (ev == null) return DesignLabel(t('ev_none'));
    final spi = ev.pv == 0 ? null : ev.ev / ev.pv;
    final cpi = ev.ac == 0 ? null : ev.ev / ev.ac;
    final rows = [
      ('pv', 'pv_hint', naira(context, ev.pv)),
      ('evv', 'ev_hint2', naira(context, ev.ev)),
      ('ac', 'ac_hint', naira(context, ev.ac)),
      ('spi', 'spi_hint', spi?.toStringAsFixed(2) ?? '—'),
      ('cpi', 'cpi_hint', cpi?.toStringAsFixed(3) ?? '—'),
      ('cv', 'cv_hint', naira(context, ev.ev - ev.ac)),
      ('sv', 'sv_hint', naira(context, ev.ev - ev.pv)),
      (
        'eac',
        'eac_hint',
        cpi == null || cpi == 0 ? '—' : naira(context, ev.bac / cpi),
      ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 10,
      children: [
        DesignTitle(t('ev')),
        DesignLabel(
          context.tr(
            'project.ctl.ev_hint',
            namedArgs: {'date': projectDay(context, ev.approved)},
          ),
        ),
        DesignSection(
          children: [
            for (final (label, hint, value) in rows)
              DesignTile(
                title: t(label),
                subtitle: t(hint),
                trailing: Text(
                  value,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
          ],
        ),
        DesignLabel(t('ev_note')),
      ],
    );
  }
}
