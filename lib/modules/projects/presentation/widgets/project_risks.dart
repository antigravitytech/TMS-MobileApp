part of '../project_detail_screen.dart';

/// The risk and issue register, and scope change requests.
class _Risks extends ConsumerWidget {
  const _Risks({required this.project});
  final ProjectDetail project;

  /// A title plus one more field, or null when cancelled.
  Future<(String, String, String)?> _ask(
    BuildContext context, {
    required String title,
    required String first,
    required String second,
    String? third,
    TextInputType? keyboard,
  }) async {
    final a = TextEditingController(),
        b = TextEditingController(),
        c = TextEditingController();
    String? error;
    final ok = await designSheet<bool>(
      context,
      title: title,
      builder: (sheet) => StatefulBuilder(
        builder: (sheet, update) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: DesignSpace.field,
          children: [
            TmsTextField(label: first, controller: a, errorText: error),
            TmsTextField(label: second, controller: b, keyboardType: keyboard),
            if (third != null)
              TmsTextField(label: third, controller: c, keyboardType: keyboard),
            DesignButton(
              context.tr('project.add'),
              onPressed: () => a.text.trim().isEmpty
                  ? update(() => error = context.tr('project.ctl.need_title'))
                  : Navigator.pop(sheet, true),
            ),
          ],
        ),
      ),
    );
    final out = ok == true
        ? (a.text.trim(), b.text.trim(), c.text.trim())
        : null;
    a.dispose();
    b.dispose();
    c.dispose();
    return out;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = project;
    final c = p.controls;
    String t(String key) => context.tr('project.ctl.$key');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 10,
      children: [
        DesignTitle(
          t('risks'),
          action: p.closed ? null : t('add_risk'),
          onTap: () async {
            final r = await _ask(
              context,
              title: t('add_risk'),
              first: t('risk_title'),
              second: t('risk_next'),
            );
            if (r == null || !context.mounted) return;
            await saveProjectChange(
              context,
              ref,
              p,
              (q, now) => q.addRisk(
                ProjectRisk(
                  id: 'r${now.microsecondsSinceEpoch}',
                  title: r.$1,
                  owner: q.me,
                  opened: now,
                  next: r.$2,
                ),
                now,
              ),
              t('risk_added'),
            );
          },
        ),
        if (c.risks.isEmpty) DesignLabel(t('none')),
        if (c.risks.isNotEmpty)
          DesignSection(
            children: [
              for (final r in c.risks)
                DesignTile(
                  icon: r.issue ? TmsIcons.warning : TmsIcons.shield,
                  color: !r.open
                      ? DesignColor.green
                      : r.issue
                      ? DesignColor.red
                      : DesignColor.amber,
                  title: '${t(r.issue ? 'issue' : 'risk')} · ${r.title}',
                  subtitle: context.tr(
                    'project.ctl.risk_line',
                    namedArgs: {
                      'owner': p.nameOf(r.owner).split(' ').first,
                      'next': r.next.isEmpty ? '—' : r.next,
                    },
                  ),
                  trailing: !r.open
                      ? Text(
                          t('closed'),
                          style: const TextStyle(
                            color: DesignColor.green,
                            fontWeight: FontWeight.w600,
                          ),
                        )
                      : p.canManage
                      ? KitMiniButton(
                          t('close'),
                          onPressed: () => saveProjectChange(
                            context,
                            ref,
                            p,
                            (q, now) => q.closeRisk(r, now),
                            t('risk_closed'),
                          ),
                        )
                      : null,
                ),
            ],
          ),
        DesignTitle(
          t('changes'),
          action: p.closed ? null : t('request'),
          onTap: () async {
            final r = await _ask(
              context,
              title: t('changes'),
              first: t('change_title'),
              second: t('change_days'),
              third: t('change_cost'),
              keyboard: TextInputType.number,
            );
            if (r == null || !context.mounted) return;
            await saveProjectChange(
              context,
              ref,
              p,
              (q, now) => q.requestChange(
                ScopeChange(
                  id: 'c${now.microsecondsSinceEpoch}',
                  title: r.$1,
                  by: q.me,
                  at: now,
                  days: int.tryParse(r.$2) ?? 0,
                  cost: double.tryParse(r.$3) ?? 0,
                ),
                now,
              ),
              t('change_saved'),
            );
          },
        ),
        if (c.changes.isEmpty) DesignLabel(t('no_changes')),
        for (final ch in c.changes)
          DesignCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 6,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        ch.title,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                    TmsChip(
                      label: context.tr(
                        'project.ctl.change_status.${ch.status.name}',
                      ),
                      color: switch (ch.status) {
                        ChangeStatus.pending => DesignColor.amber,
                        ChangeStatus.approved => DesignColor.green,
                        ChangeStatus.rejected => DesignColor.red,
                      },
                      compact: true,
                    ),
                  ],
                ),
                DesignLabel(
                  context.tr(
                    'project.ctl.change_line',
                    namedArgs: {
                      'by': p.nameOf(ch.by).split(' ').first,
                      'days': '${ch.days}',
                      'cost': naira(context, ch.cost),
                    },
                  ),
                ),
                if (p.canManage && ch.status == ChangeStatus.pending)
                  Row(
                    spacing: 8,
                    children: [
                      Expanded(
                        child: KitMiniButton(
                          t('approve'),
                          primary: true,
                          onPressed: () => saveProjectChange(
                            context,
                            ref,
                            p,
                            (q, now) => q.decideChange(ch, true, now),
                            t('decided'),
                          ),
                        ),
                      ),
                      Expanded(
                        child: KitMiniButton(
                          t('reject'),
                          onPressed: () => saveProjectChange(
                            context,
                            ref,
                            p,
                            (q, now) => q.decideChange(ch, false, now),
                            t('decided'),
                          ),
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ),
      ],
    );
  }
}
