part of 'project_overview_tab.dart';

class _Actions extends ConsumerWidget {
  const _Actions(this.project, this.actions, {required this.onTab});
  final ProjectDetail project;
  final List<PriorityAction> actions;
  final ValueChanged<ProjectTab> onTab;

  (IconData, Color, String, String, String) _words(
    BuildContext context,
    PriorityAction a,
  ) {
    final p = project;
    String sub(String key, Map<String, String> args) =>
        context.tr('project.pa.$key', namedArgs: args);
    final text = context.tr(
      'project.pa.${a.kind.name}',
      namedArgs: {'name': a.name},
    );
    return switch (a.kind) {
      PriorityKind.blocked => (
        TmsIcons.blocked,
        DesignColor.red,
        text,
        sub('blocked_sub', {
          'help': switch (a.task!.blocker?.help) {
            final help? when help.isNotEmpty => help,
            _ => '—',
          },
          'who': p.firstName(a.task!.blocker?.owner),
          'date': projectShortDay(context, a.task!.blocker?.check),
        }),
        context.tr('project.open'),
      ),
      PriorityKind.review => (
        TmsIcons.verified,
        DesignColor.amber,
        text,
        p.stillToConfirm(a.deliverable!).contains(p.me)
            ? context.tr('project.pa.you_review')
            : sub('submitted_by', {
                'who': p.firstName(
                  a.deliverable!.submittedBy ?? a.deliverable!.owner,
                ),
              }),
        context.tr('project.review'),
      ),
      PriorityKind.overdue => (
        TmsIcons.timer,
        DesignColor.red,
        text,
        sub('was_due', {
          'date': projectDay(context, p.schedule[a.task!.id]?.end),
          'who': p.firstName(a.task!.owner),
        }),
        context.tr('project.open'),
      ),
      PriorityKind.decision => (
        TmsIcons.poll,
        DesignColor.amber,
        text,
        context.plural(
          'project.pa.decision_sub',
          workDiff(a.decision!.requested ?? today(), today()),
          namedArgs: {'date': projectShortDay(context, a.decision!.requiredBy)},
        ),
        context.tr('project.decide'),
      ),
    };
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) => ProjectCard(
    title: context.tr('project.priority_actions'),
    spacing: 14,
    children: [
      if (actions.isEmpty) DesignLabel(context.tr('project.nothing_needs_you')),
      for (final a in actions.take(4))
        if (_words(context, a) case (
          final icon,
          final color,
          final text,
          final sub,
          final label,
        ))
          Row(
            spacing: 10,
            children: [
              Icon(icon, size: 20, color: color),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 2,
                  children: [
                    Text(
                      text,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    DesignLabel(sub),
                  ],
                ),
              ),
              KitMiniButton(
                label,
                onPressed: () => switch (a) {
                  (
                    :final task?,
                    kind: _,
                    name: _,
                    deliverable: _,
                    decision: _,
                  ) =>
                    showPlanTask(context, ref, project.id, task.id),
                  (
                    :final deliverable?,
                    kind: _,
                    name: _,
                    task: _,
                    decision: _,
                  ) =>
                    showDeliverable(context, ref, project.id, deliverable.id),
                  _ => onTab(ProjectTab.governance),
                },
              ),
            ],
          ),
      if (actions.length > 4)
        DesignLabel(context.plural('project.more_in_work', actions.length - 4)),
    ],
  );
}

class _Health extends StatelessWidget {
  const _Health(this.project);
  final ProjectDetail project;

  @override
  Widget build(BuildContext context) {
    final h = project.health;
    return ProjectCard(
      title: context.tr('project.health_title'),
      action: KitMiniButton(
        context.tr('project.why'),
        onPressed: () => showHealthEvidence(context, project.id),
      ),
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            StateChip(
              healthName(context, h.overall),
              healthColor(context, h.overall),
            ),
            if (h.overridden)
              DesignLabel(
                context.tr(
                  'project.override_computed',
                  namedArgs: {'h': healthName(context, h.computed)},
                ),
              ),
          ],
        ),
        if (h.note case final note?)
          DesignLabel(reasonText(context, note))
        else
          for (final (name, level, reasons) in healthParts(h))
            if (reasons.isNotEmpty)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 10,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 5),
                    child: CircleAvatar(
                      radius: 4,
                      backgroundColor: levelColor(context, level),
                    ),
                  ),
                  Expanded(
                    child: ProjectFact(
                      '${context.tr('project.dim.$name')} · '
                      '${levelName(context, level)}',
                      reasonText(context, reasons.first),
                    ),
                  ),
                ],
              ),
        DesignLabel(context.tr('project.health_rules')),
      ],
    );
  }
}

class _MilestoneRow extends StatelessWidget {
  const _MilestoneRow(this.project, this.milestone);
  final ProjectDetail project;
  final PlanMilestone milestone;

  @override
  Widget build(BuildContext context) {
    final (plan, m) = (project.plan, milestone);
    final done = plan.milestoneDone(m);
    final at = plan.milestoneForecast(m, project.schedule);
    final late = plan.milestoneSlip(m, project.schedule) > 0;
    return Row(
      spacing: 10,
      children: [
        Icon(
          done ? TmsIcons.checkCircle : TmsIcons.flag,
          size: 18,
          color: done
              ? DesignColor.green
              : late
              ? DesignColor.amber
              : context.muted,
        ),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                m.name,
                style: const TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
              DesignLabel(
                done
                    ? context.tr('project.del.accepted')
                    : late
                    ? context.tr(
                        'project.forecast_short',
                        namedArgs: {'date': projectShortDay(context, at)},
                      )
                    : context.tr(
                        at == null ? 'project.no_forecast' : 'project.on_time',
                      ),
                color: late ? DesignColor.amber : null,
              ),
            ],
          ),
        ),
        Text(
          projectShortDay(context, plan.milestoneReference(m)),
          style: TextStyle(fontSize: 13, color: context.muted),
        ),
      ],
    );
  }
}

class _MoneyLine extends StatelessWidget {
  const _MoneyLine(this.label, this.amount);
  final String label;
  final double? amount;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(child: DesignLabel(label)),
      Text(
        naira(context, amount),
        style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
      ),
    ],
  );
}

class _ActivityRow extends StatelessWidget {
  const _ActivityRow(this.project, this.entry);
  final ProjectDetail project;
  final PlanEntry entry;

  @override
  Widget build(BuildContext context) {
    final system = entry.who == 'system' || entry.who.isEmpty;
    final name = system
        ? context.tr('project.system')
        : project.nameOf(entry.who);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 10,
      children: [
        PersonFace(name, photo: system ? null : project.photoOf(entry.who)),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 2,
            children: [
              Text(entry.text, style: const TextStyle(fontSize: 14)),
              DesignLabel(
                '${system ? name : project.firstName(entry.who)} · '
                '${projectDay(context, parseDay(entry.at))}',
              ),
            ],
          ),
        ),
      ],
    );
  }
}
