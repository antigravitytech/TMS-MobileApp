import '../../domain/rescue_rules.dart';
import 'project_ui.dart';

/// This week's facts, your note on them, and the reports saved so far.
class ProjectReportsTab extends StatelessWidget {
  const ProjectReportsTab(this.project, {super.key});
  final ProjectDetail project;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: DesignSpace.item,
    children: [
      _WeeklyReport(project),
      _MilestoneDrift(project),
      _Snapshots(project.plan.snapshots),
    ],
  );
}

/// What was delivered, is due, is late, is stuck and needs a decision.
class ReportFacts extends StatelessWidget {
  const ReportFacts(this.project, {super.key});
  final ProjectDetail project;

  @override
  Widget build(BuildContext context) {
    final r = weeklyReport(project.plan, project.schedule);
    String named(String key, String name) =>
        context.tr(key, namedArgs: {'name': name});
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 14,
      children: [
        for (final (key, icon, color, lines) in [
          ('delivered', TmsIcons.checkCircle, DesignColor.green, r.accepted),
          (
            'due',
            TmsIcons.calendar,
            DesignColor.blue,
            [
              for (final (name, at) in r.due)
                '$name · ${projectShortDay(context, at)}',
            ],
          ),
          (
            'overdue',
            TmsIcons.timer,
            DesignColor.red,
            [
              for (final (name, at) in r.overdue)
                at == null
                    ? name
                    : context.tr(
                        'project.rep.del_overdue',
                        namedArgs: {
                          'name': name,
                          'date': projectShortDay(context, at),
                        },
                      ),
            ],
          ),
          (
            'blocked',
            TmsIcons.blocked,
            DesignColor.red,
            [for (final (name, why) in r.blocked) '$name — $why'],
          ),
          (
            'decisions',
            TmsIcons.poll,
            DesignColor.amber,
            [
              for (final name in r.reviews) named('project.accept_x', name),
              ...r.decisions,
              for (final name in r.changes) named('project.change_x', name),
            ],
          ),
        ])
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 4,
            children: [
              Row(
                spacing: 6,
                children: [
                  Icon(icon, size: 16, color: color),
                  Expanded(
                    child: Text(
                      '${context.tr('project.rep.$key')} · ${lines.length}',
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: color,
                      ),
                    ),
                  ),
                ],
              ),
              if (lines.isEmpty) DesignLabel(context.tr('project.none')),
              for (final line in lines)
                Text(line, style: const TextStyle(fontSize: 14, height: 1.4)),
            ],
          ),
      ],
    );
  }
}

class _WeeklyReport extends ConsumerStatefulWidget {
  const _WeeklyReport(this.project);
  final ProjectDetail project;

  @override
  ConsumerState<_WeeklyReport> createState() => _WeeklyReportState();
}

class _WeeklyReportState extends ConsumerState<_WeeklyReport> {
  final _note = TextEditingController();
  var _busy = false;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _busy = true);
    final saved = await saveProject(
      context,
      ref,
      widget.project.id,
      (e) => e.saveSnapshot(_note.text),
      done: context.tr('project.snap_saved'),
    );
    if (!mounted) return;
    if (saved) _note.clear();
    setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.project;
    return ProjectCard(
      title: context.tr('project.weekly_report'),
      spacing: DesignSpace.field,
      children: [
        ReportFacts(p),
        if (p.can.manage) ...[
          TmsTextField(
            label: context.tr('project.your_note'),
            controller: _note,
            minLines: 3,
            maxLines: 8,
            fillColor: context.background,
          ),
          DesignButton(
            context.tr('project.save_snapshot'),
            icon: TmsIcons.report,
            busy: _busy,
            onPressed: _save,
          ),
        ],
        if (p.plan.baseline == null)
          DesignLabel(context.tr('project.missing_baseline_report')),
      ],
    );
  }
}

class _MilestoneDrift extends StatelessWidget {
  const _MilestoneDrift(this.project);
  final ProjectDetail project;

  @override
  Widget build(BuildContext context) {
    final (p, plan) = (project, project.plan);
    return ProjectCard(
      title: context.tr(
        'project.ms_vs_forecast',
        namedArgs: {
          'ref': switch (plan.baseline) {
            final b? => 'v${b.version}',
            null => context.tr('project.committed'),
          },
        },
      ),
      children: [
        if (plan.milestones.isEmpty)
          DesignLabel(context.tr('project.none_yet')),
        if (p.schedule.ok)
          for (final m in plan.milestones)
            if ((
                  plan.milestoneReference(m),
                  plan.milestoneForecast(m, p.schedule),
                )
                case (final ref, final at))
              Row(
                spacing: 10,
                children: [
                  Expanded(child: Text(m.name)),
                  switch (ref == null || at == null
                      ? null
                      : workDiff(ref, at)) {
                    null => DesignLabel(context.tr('project.health.na')),
                    0 => DesignLabel(context.tr('project.on_plan')),
                    final days when days > 0 => DesignLabel(
                      context.plural('project.plus_days', days),
                      color: days > 5 ? DesignColor.red : DesignColor.amber,
                    ),
                    final days => DesignLabel(
                      context.plural('project.minus_days', -days),
                      color: DesignColor.green,
                    ),
                  },
                ],
              ),
      ],
    );
  }
}

class _Snapshots extends StatelessWidget {
  const _Snapshots(this.snapshots);
  final List<PlanSnapshot> snapshots;

  void _open(BuildContext context, PlanSnapshot s) => designSheet<void>(
    context,
    title: context.tr(
      'project.snapshot_of',
      namedArgs: {'date': projectDay(context, parseDay(s.at))},
    ),
    builder: (sheet) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: DesignSpace.item,
      children: [
        DesignLabel(sheet.tr('project.frozen_note')),
        Text(
          sheet.tr(
            'project.snap_facts',
            namedArgs: {
              'a': percentText(sheet, s.delivery),
              'b': percentText(sheet, s.completion),
            },
          ),
        ),
        for (final (name, at) in s.milestones)
          ProjectFact(name, projectDay(sheet, at)),
        if (s.narrative.isNotEmpty)
          DesignCard(
            child: Text(s.narrative, style: const TextStyle(height: 1.4)),
          ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) => ProjectCard(
    title: context.tr('project.saved_snapshots'),
    spacing: 0,
    children: [
      if (snapshots.isEmpty) DesignLabel(context.tr('project.none_yet')),
      for (final s in snapshots)
        DesignTile(
          title: projectDay(context, parseDay(s.at)),
          subtitle: context.tr(
            'project.accepted_pct',
            namedArgs: {'pct': percentText(context, s.delivery)},
          ),
          icon: TmsIcons.report,
          onTap: () => _open(context, s),
        ),
    ],
  );
}
