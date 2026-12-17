import '../../domain/rescue_rules.dart';
import 'project_money_tab.dart' show EarnedValueCard;
import 'project_reports_tab.dart' show ReportFacts;
import 'project_ui.dart';

/// Ways to recover a late milestone, earned value and this week's facts.
class ProjectAnalyticsTab extends StatelessWidget {
  const ProjectAnalyticsTab(this.project, {super.key});
  final ProjectDetail project;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: DesignSpace.item,
    children: [
      _Rescue(project),
      if (project.can.seeMoney) EarnedValueCard(project.plan),
      ProjectCard(
        title: context.tr('project.weekly_report'),
        children: [ReportFacts(project)],
      ),
    ],
  );
}

class _Rescue extends ConsumerStatefulWidget {
  const _Rescue(this.project);
  final ProjectDetail project;

  @override
  ConsumerState<_Rescue> createState() => _RescueState();
}

class _RescueState extends ConsumerState<_Rescue> {
  /// The plan the options were worked out on.
  late int _version = widget.project.plan.version;
  var _busy = false;

  Future<void> _commit(RescueOption option, String name) async {
    if (_busy) return;
    final p = widget.project;
    if (p.plan.version != _version) {
      setState(() => _version = p.plan.version);
      designToast(context, context.tr('project.rs.stale'));
      return;
    }
    setState(() => _busy = true);
    await saveProject(
      context,
      ref,
      p.id,
      (e) => e.commitRescue(option),
      done: context.tr('project.rs.committed', namedArgs: {'name': name}),
    );
    if (!mounted) return;
    setState(() {
      _busy = false;
      _version =
          ref.read(projectDetailProvider(p.id)).value?.plan.version ?? _version;
    });
  }

  String _name(RescueOption o) => context.tr('project.rs.${o.kind.name}');

  @override
  Widget build(BuildContext context) {
    final p = widget.project;
    final rescue = p.plan.closed ? null : rescuePlan(p.plan);
    if (rescue == null) {
      return ProjectCard(
        title: context.tr('project.rs.title'),
        children: [DesignLabel(context.tr('project.rs.nothing'))],
      );
    }
    final (:late, :options, :best) = rescue;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: DesignSpace.item,
      children: [
        DesignTitle(context.tr('project.rs.title')),
        DesignLabel(
          context.tr(
            'project.rs.intro',
            namedArgs: {
              'name': late.name,
              'f': projectDay(context, late.at),
              'ref': projectDay(context, late.due),
            },
          ),
        ),
        for (final o in options)
          _Option(
            p,
            o,
            name: _name(o),
            best: o.kind == best?.kind,
            busy: _busy,
            onCommit: p.can.manage && o.kind != RescueKind.keep
                ? () => _commit(o, _name(o))
                : null,
          ),
        DesignLabel(
          best == null
              ? context.tr('project.rs.none_recovers')
              : context.tr(
                  'project.rs.best_note',
                  namedArgs: {'name': _name(best), 'ms': late.name},
                ),
        ),
        DesignLabel(context.tr('project.rs.commit_note')),
      ],
    );
  }
}

class _Option extends StatelessWidget {
  const _Option(
    this.project,
    this.option, {
    required this.name,
    required this.best,
    required this.busy,
    required this.onCommit,
  });
  final ProjectDetail project;
  final RescueOption option;
  final String name;
  final bool best, busy;
  final VoidCallback? onCommit;

  @override
  Widget build(BuildContext context) {
    final (plan, o) = (project.plan, option);
    final list = o.subjects.join(', ');
    return ProjectCard(
      title: name,
      action: best
          ? StateChip(context.tr('project.rs.recommended'), DesignColor.green)
          : null,
      children: [
        for (final m in plan.milestones)
          if (!plan.milestoneDone(m))
            Row(
              spacing: 10,
              children: [
                Expanded(child: DesignLabel(m.name)),
                if ((o.forecasts[m.id], plan.milestoneReference(m)) case (
                  final at,
                  final due,
                ))
                  Text(
                    projectShortDay(context, at),
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: at != null && due != null && at.isAfter(due)
                          ? DesignColor.amber
                          : DesignColor.green,
                    ),
                  ),
              ],
            ),
        ProjectFact(
          context.tr('project.rs.finish'),
          projectDay(context, o.finish),
        ),
        if (project.can.seeMoney)
          ProjectFact(
            context.tr('project.rs.cost'),
            o.cost == 0
                ? '—'
                : '${o.cost > 0 ? '+' : ''}${naira(context, o.cost)}',
          ),
        ProjectFact(context.tr('project.rs.assumptions'), switch (o.kind) {
          RescueKind.keep => context.tr('project.rs.no_change'),
          RescueKind.capacity => [
            if (list.isNotEmpty)
              context.tr('project.rs.cap_a', namedArgs: {'list': list}),
            context.tr('project.rs.cap_b'),
          ].join('\n'),
          RescueKind.scope => [
            context.tr('project.rs.scope_a', namedArgs: {'name': list}),
            context.tr('project.rs.scope_b'),
          ].join('\n'),
        }),
        if (onCommit != null)
          DesignButton(
            context.tr('project.rs.commit', namedArgs: {'name': name}),
            secondary: !best,
            onPressed: busy ? null : onCommit,
          ),
      ],
    );
  }
}
