part of '../project_detail_screen.dart';

/// The weekly promise report, milestone variance and saved snapshots.
class _Reports extends ConsumerStatefulWidget {
  const _Reports({required this.project});
  final ProjectDetail project;
  @override
  ConsumerState<_Reports> createState() => _ReportsState();
}

class _ReportsState extends ConsumerState<_Reports> {
  final _note = TextEditingController();

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.project;
    final r = weeklyReport(p, DateTime.now());
    String t(String key) => context.tr('project.ctl.$key');
    final day = DateFormat('d MMM', context.locale.toString());
    Widget block(String key, List<String> lines) => DesignCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 4,
        children: [
          Text(
            '${t(key)} · ${lines.length}',
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          if (lines.isEmpty)
            DesignLabel(t('none'))
          else
            for (final l in lines) DesignLabel('• $l'),
        ],
      ),
    );
    String task(PlanTask x) => '${x.title} · ${day.format(x.end)}';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 10,
      children: [
        DesignTitle(t('report')),
        block('delivered', r.delivered),
        block('due7', [for (final x in r.due) task(x)]),
        block('overdue', [for (final x in r.overdue) task(x)]),
        block('blocked', [for (final x in r.blocked) task(x)]),
        block('decisions_needed', r.decisions),
        TmsTextField(label: t('note'), controller: _note),
        DesignButton(
          t('save_snapshot'),
          icon: TmsIcons.camera,
          onPressed: () {
            final narrative = _note.text.trim();
            _note.clear();
            saveProjectChange(
              context,
              ref,
              p,
              (q, now) => q.saveSnapshot(narrative, now),
              t('snapshot_saved'),
            );
          },
        ),
        DesignTitle(t('vs_baseline')),
        DesignSection(
          children: [
            for (final m in p.milestones)
              Builder(
                builder: (context) {
                  final v = baselineVariance(p, m);
                  final color = v == null || v == 0
                      ? DesignColor.green
                      : v > 5
                      ? DesignColor.red
                      : v > 0
                      ? DesignColor.amber
                      : DesignColor.green;
                  return DesignTile(
                    leading: Icon(TmsIcons.flag, color: color, size: 20),
                    title: m.name,
                    trailing: Text(
                      v == null || v == 0
                          ? t('on_plan')
                          : v > 0
                          ? context.plural('project.ctl.days_late', v)
                          : context.plural('project.ctl.days_early', -v),
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: color,
                      ),
                    ),
                  );
                },
              ),
          ],
        ),
        DesignLabel(t('vs_hint')),
        DesignTitle(t('snapshots')),
        DesignLabel(t('snapshots_hint')),
        if (p.controls.snapshots.isEmpty)
          DesignLabel(t('no_snapshots'))
        else
          DesignSection(
            children: [
              for (final s in p.controls.snapshots.reversed)
                DesignTile(
                  icon: TmsIcons.report,
                  title: projectDay(context, s.at),
                  subtitle: s.narrative.isEmpty ? null : s.narrative,
                ),
            ],
          ),
      ],
    );
  }
}
