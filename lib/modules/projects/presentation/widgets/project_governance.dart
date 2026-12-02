part of '../project_detail_screen.dart';

Color _gateColor(GateStatus s) => switch (s) {
  GateStatus.approved => DesignColor.green,
  GateStatus.conditional => DesignColor.teal,
  GateStatus.requested => DesignColor.amber,
  GateStatus.rejected => DesignColor.red,
  GateStatus.notStarted => DesignColor.purple,
};

/// Stage gates, decisions and the outcome ledger.
class _Governance extends ConsumerWidget {
  const _Governance({required this.project});
  final ProjectDetail project;

  Future<void> _gate(
    BuildContext context,
    WidgetRef ref,
    StageGate g,
    GateStatus status,
  ) async {
    var reason = '';
    if (status == GateStatus.conditional || status == GateStatus.rejected) {
      final note = TextEditingController();
      final ok = await designSheet<bool>(
        context,
        title: g.name,
        builder: (sheet) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: DesignSpace.field,
          children: [
            TmsTextField(
              label: context.tr('project.ctl.gate_reason'),
              controller: note,
            ),
            DesignButton(
              context.tr(
                status == GateStatus.rejected
                    ? 'project.ctl.reject'
                    : 'project.ctl.approve_conditions',
              ),
              color: status == GateStatus.rejected ? DesignColor.red : null,
              onPressed: () => Navigator.pop(sheet, true),
            ),
          ],
        ),
      );
      reason = note.text.trim();
      note.dispose();
      if (ok != true || !context.mounted) return;
    }
    await saveProjectChange(
      context,
      ref,
      project,
      (q, now) => q.setGate(g, status, now, reason: reason),
      context.tr('project.ctl.gate_saved'),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = project;
    final c = p.controls;
    String t(String key) => context.tr('project.ctl.$key');
    String day(DateTime d) => projectDay(context, d);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 10,
      children: [
        DesignTitle(t('gates')),
        if (c.gates.isEmpty) DesignLabel(t('none')),
        for (final g in c.gates)
          DesignCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 8,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        g.name,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    TmsChip(
                      label: context.tr(
                        'project.ctl.gate_status.${g.status.name}',
                      ),
                      color: _gateColor(g.status),
                      dot: true,
                      compact: true,
                    ),
                  ],
                ),
                if (g.mandatory) DesignLabel(t('mandatory')),
                for (final (name, done) in g.evidence)
                  Row(
                    spacing: 8,
                    children: [
                      Icon(
                        done ? TmsIcons.checkCircleFilled : TmsIcons.circle,
                        size: 16,
                        color: done ? DesignColor.green : context.muted,
                      ),
                      Expanded(
                        child: Text(
                          name,
                          style: const TextStyle(fontSize: 13.5),
                        ),
                      ),
                    ],
                  ),
                DesignLabel(
                  context.tr(
                    'project.ctl.evidence',
                    namedArgs: {
                      'done': '${g.evidence.where((e) => e.$2).length}',
                      'total': '${g.evidence.length}',
                    },
                  ),
                ),
                if (g.at != null && g.decidedBy.isNotEmpty)
                  DesignLabel(
                    '${p.nameOf(g.decidedBy)} · ${day(g.at!)}${g.reason.isEmpty ? '' : ' · ${g.reason}'}',
                  ),
                if (p.canManage && g.status == GateStatus.requested)
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      KitMiniButton(
                        t('approve'),
                        primary: true,
                        onPressed: () =>
                            _gate(context, ref, g, GateStatus.approved),
                      ),
                      KitMiniButton(
                        t('approve_conditions'),
                        onPressed: () =>
                            _gate(context, ref, g, GateStatus.conditional),
                      ),
                      KitMiniButton(
                        t('reject'),
                        onPressed: () =>
                            _gate(context, ref, g, GateStatus.rejected),
                      ),
                    ],
                  )
                else if (p.canManage && g.status == GateStatus.notStarted)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: KitMiniButton(
                      t('request_gate'),
                      onPressed: () =>
                          _gate(context, ref, g, GateStatus.requested),
                    ),
                  ),
              ],
            ),
          ),
        DesignTitle(t('decisions')),
        if (c.decisions.isEmpty) DesignLabel(t('none')),
        if (c.decisions.isNotEmpty)
          DesignSection(
            children: [
              for (final d in c.decisions)
                DesignTile(
                  icon: d.decided ? TmsIcons.checkCircle : TmsIcons.clock,
                  color: d.decided ? DesignColor.green : DesignColor.amber,
                  title: d.title,
                  subtitle: d.decided
                      ? context.tr(
                          'project.ctl.decided_line',
                          namedArgs: {
                            'decision': d.decision,
                            'who': p.nameOf(d.by),
                            'date': d.at == null ? '' : day(d.at!),
                          },
                        )
                      : context.tr(
                          'project.ctl.requested_line',
                          namedArgs: {
                            'date': d.requested == null
                                ? '—'
                                : day(d.requested!),
                            'need': d.requiredBy == null
                                ? '—'
                                : day(d.requiredBy!),
                          },
                        ),
                  onTap: !d.decided && p.canManage
                      ? () => _decide(context, ref, p, d)
                      : null,
                ),
            ],
          ),
        DesignTitle(t('benefits')),
        DesignLabel(t('benefits_hint')),
        if (c.benefits.isEmpty) DesignLabel(t('no_benefits')),
        for (final b in c.benefits)
          DesignCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 4,
              children: [
                Text(
                  b.name,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                DesignLabel(
                  context.tr(
                    'project.ctl.benefit_line',
                    namedArgs: {'baseline': b.baseline, 'target': b.target},
                  ),
                ),
                if (b.status.isNotEmpty)
                  DesignLabel(b.status, color: DesignColor.amber),
                if (b.due != null)
                  DesignLabel(
                    context.tr(
                      'project.ctl.benefit_due',
                      namedArgs: {
                        'date': day(b.due!),
                        'owner': p.nameOf(b.owner),
                      },
                    ),
                  ),
              ],
            ),
          ),
        if (c.benefits.isNotEmpty) DesignLabel(t('benefits_note')),
      ],
    );
  }
}
