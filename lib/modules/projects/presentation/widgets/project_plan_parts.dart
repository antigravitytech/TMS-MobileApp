part of 'project_plan_tab.dart';

/// Milestones, then every task's dates under its deliverable.
class _Schedule extends ConsumerWidget {
  const _Schedule(this.project);
  final ProjectDetail project;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final (p, plan) = (project, project.plan);
    final baseline = plan.baseline;
    final small = TextStyle(fontSize: 12.5, color: context.muted);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: DesignSpace.item,
      children: [
        if (plan.milestones.isNotEmpty)
          ProjectCard(
            title: context.tr('project.milestones'),
            children: [
              for (final m in plan.milestones)
                Row(
                  spacing: 10,
                  children: [
                    const Icon(
                      TmsIcons.flag,
                      size: 18,
                      color: DesignColor.amber,
                    ),
                    Expanded(
                      child: Text(
                        m.name,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ),
                    Text(
                      '${projectShortDay(context, plan.milestoneReference(m))}'
                      ' → ${projectShortDay(context, plan.milestoneForecast(m, p.schedule))}',
                      style: small.copyWith(
                        color: plan.milestoneSlip(m, p.schedule) > 0
                            ? DesignColor.amber
                            : null,
                      ),
                    ),
                  ],
                ),
            ],
          ),
        for (final d in plan.deliverables)
          if (plan.tasksOf(d.id) case final tasks when tasks.isNotEmpty)
            ProjectCard(
              title: d.name,
              spacing: 0,
              children: [
                for (final t in tasks)
                  if (p.schedule[t.id] case final slot?)
                    InkWell(
                      onTap: () => showPlanTask(context, ref, p.id, t.id),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: Row(
                          spacing: 10,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                spacing: 2,
                                children: [
                                  Text(t.title),
                                  Text(
                                    '${projectShortDay(context, slot.start)} – '
                                    '${projectShortDay(context, slot.end)}',
                                    style: small,
                                  ),
                                  if (baseline?.tasks[t.id] case (
                                    final from,
                                    final to,
                                  ) when from != slot.start || to != slot.end)
                                    Text(
                                      context.tr(
                                        'project.baseline_bar',
                                        namedArgs: {
                                          'v': '${baseline!.version}',
                                          'a': projectShortDay(context, from),
                                          'z': projectShortDay(context, to),
                                        },
                                      ),
                                      style: small,
                                    ),
                                ],
                              ),
                            ),
                            if (plan.advanced && slot.critical && t.open)
                              StateChip(
                                context.tr('project.critical_short'),
                                DesignColor.red,
                              ),
                          ],
                        ),
                      ),
                    ),
              ],
            ),
        DesignLabel(context.tr('project.legend_calendar')),
      ],
    );
  }
}

/// What a slip on one task would move, without changing anything.
class _Ripple extends ConsumerStatefulWidget {
  const _Ripple(this.project);
  final ProjectDetail project;

  @override
  ConsumerState<_Ripple> createState() => _RippleState();
}

class _RippleState extends ConsumerState<_Ripple> {
  String? _task;
  var _days = 3;

  /// Nothing is shown until it's asked for.
  var _shown = false;

  Future<void> _raise(PlanTask t, int days, List<String> milestones) =>
      saveProject(
        context,
        ref,
        widget.project.id,
        (e) => e.requestSlip(
          title: context.plural(
            'project.slip_change_title',
            _days,
            namedArgs: {'name': t.title},
          ),
          task: t.id,
          slip: _days,
          projectDays: days,
          milestones: milestones,
        ),
        done: context.tr('project.change_raised'),
      );

  @override
  Widget build(BuildContext context) {
    final p = widget.project;
    final open = [
      for (final t in p.plan.tasks)
        if (t.open) t,
    ];
    if (open.isEmpty) return const SizedBox.shrink();
    final task = open.where((t) => t.id == _task).firstOrNull ?? open.first;
    final moved = _shown ? ripple(p.plan, task.id, _days) : null;
    return ProjectCard(
      title: context.tr('project.delay_ripple'),
      spacing: DesignSpace.item,
      children: [
        DesignLabel(context.tr('project.preview_only')),
        TmsDropdownField<String>(
          label: context.tr('common.tasks'),
          value: task.id,
          options: [for (final t in open) t.id],
          format: (id) => p.plan.task(id)?.title ?? '',
          onChanged: (id) => setState(() => _task = id),
        ),
        TmsDropdownField<int>(
          label: context.tr('project.delay'),
          value: _days,
          options: const [1, 2, 3, 5, 10],
          format: (n) => context.plural('project.slip_days', n),
          onChanged: (n) => setState(() => _days = n),
        ),
        if (!_shown)
          DesignButton(
            context.tr('project.preview'),
            secondary: true,
            onPressed: () => setState(() => _shown = true),
          )
        else if (moved == null)
          ProjectNote(
            context.tr('project.cannot_preview'),
            color: DesignColor.red,
          )
        else ...[
          Text(
            [
              context.plural(
                'project.ripple_head',
                _days,
                namedArgs: {'name': task.title},
              ),
              moved.days > 0
                  ? context.plural(
                      'project.ripple_moves',
                      moved.days,
                      namedArgs: {
                        'a': projectDay(context, moved.before),
                        'z': projectDay(context, moved.after),
                      },
                    )
                  : context.tr('project.ripple_absorbed'),
            ].join(' '),
            style: const TextStyle(height: 1.4),
          ),
          for (final m in moved.milestones)
            ProjectFact(
              m.name,
              '${projectShortDay(context, m.before)} → '
              '${projectShortDay(context, m.after)} (+${m.days})',
            ),
          if (moved.days > 0 && p.can.decide && !p.plan.closed)
            DesignButton(
              context.tr('project.raise_change'),
              secondary: true,
              onPressed: () => _raise(task, moved.days, [
                for (final m in moved.milestones) m.name,
              ]),
            ),
        ],
      ],
    );
  }
}

/// Which task must finish before which. A link that would make a circle is
/// refused.
class _Dependencies extends ConsumerStatefulWidget {
  const _Dependencies(this.project);
  final ProjectDetail project;

  @override
  ConsumerState<_Dependencies> createState() => _DependenciesState();
}

class _DependenciesState extends ConsumerState<_Dependencies> {
  String? _before, _after;
  (String, Color)? _said;

  Future<void> _add(PlanTask before, PlanTask after) async {
    final p = widget.project;
    void refuse(String text) => setState(() => _said = (text, DesignColor.red));
    if (before.id == after.id) return refuse(context.tr('project.dep_self'));
    if (after.deps.any((d) => d.id == before.id)) {
      return refuse(context.tr('project.dep_exists'));
    }
    if (cycleIfLinked(p.plan, after.id, before.id) case final path?) {
      return refuse(
        context.tr(
          'project.dep_loop',
          namedArgs: {'path': taskPath(p.plan, path)},
        ),
      );
    }
    final done = context.tr('project.dep_added');
    final saved = await saveProject(
      context,
      ref,
      p.id,
      (e) => e.linkTask(after.id, before.id),
    );
    if (mounted) {
      setState(() => _said = saved ? (done, DesignColor.green) : null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final plan = widget.project.plan;
    final live = [
      for (final t in plan.tasks)
        if (t.state != PlanTaskState.cancelled) t,
    ];
    final links = [
      for (final t in plan.tasks)
        for (final d in t.deps)
          if (plan.task(d.id) case final before?) (before.title, t.title),
    ];
    final before = live.where((t) => t.id == _before).firstOrNull;
    final after = live.where((t) => t.id == _after).firstOrNull;
    Widget pick(String label, PlanTask? value, ValueChanged<String> onPicked) =>
        TmsDropdownField<String>(
          label: label,
          value: value?.id,
          options: [for (final t in live) t.id],
          format: (id) => plan.task(id)?.title ?? '',
          onChanged: (id) => setState(() {
            onPicked(id);
            _said = null;
          }),
        );
    return ProjectCard(
      title: context.tr('project.dependencies'),
      spacing: DesignSpace.item,
      children: [
        for (final (from, to) in links)
          Row(
            spacing: 8,
            children: [
              Expanded(child: DesignLabel(from)),
              Icon(TmsIcons.arrowForward, size: 15, color: context.muted),
              Expanded(child: Text(to, style: const TextStyle(fontSize: 14))),
            ],
          ),
        if (links.isEmpty) DesignLabel(context.tr('project.none_yet')),
        if (widget.project.can.manage && !plan.closed && live.length > 1) ...[
          pick(context.tr('project.dep_first'), before, (id) => _before = id),
          pick(
            context.tr('project.must_finish_before'),
            after,
            (id) => _after = id,
          ),
          DesignButton(
            context.tr('project.dep_add'),
            icon: TmsIcons.link,
            secondary: true,
            onPressed: before == null || after == null
                ? null
                : () => _add(before, after),
          ),
        ],
        if (_said case (final text, final color)?)
          DesignLabel(text, color: color),
      ],
    );
  }
}
