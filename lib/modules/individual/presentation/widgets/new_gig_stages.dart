part of '../new_gig_screen.dart';

/// "Stages and tasks": numbered stages with editable names, a Milestone
/// toggle, tasks with how many days each takes, "Add a task" and "Add
/// stage".
class _GigStages extends StatelessWidget {
  const _GigStages({
    required this.state,
    required this.form,
    required this.stageName,
    required this.milestoneHint,
  });
  final NewGigState state;
  final NewGigController form;
  final String Function(int n) stageName;

  /// Why mark a milestone, in the workspace's words.
  final String milestoneHint;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: DesignSpace.label,
    children: [
      Row(
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        children: [
          Expanded(
            child: Text(
              context.tr('individual.new_gig.stages'),
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
            ),
          ),
          Text(
            context.plural(
              'individual.new_gig.summary',
              state.taskCount,
              namedArgs: {
                'stages': context.plural(
                  'individual.new_gig.stage_count',
                  state.stages.length,
                ),
              },
            ),
            style: TextStyle(fontSize: 12, color: context.muted),
          ),
        ],
      ),
      for (final (i, stage) in state.stages.indexed)
        _StageCard(
          key: ValueKey(stage.id),
          number: i + 1,
          stage: stage,
          form: form,
          removable: state.stages.length > 1,
          milestoneHint: milestoneHint,
        ),
      Align(
        alignment: Alignment.centerLeft,
        child: TextButton.icon(
          onPressed: () => form.addStage(stageName(state.stages.length + 1)),
          icon: const Icon(TmsIcons.add, size: 18),
          label: Text(context.tr('individual.new_gig.add_stage')),
        ),
      ),
    ],
  );
}

class _StageCard extends StatelessWidget {
  const _StageCard({
    super.key,
    required this.number,
    required this.stage,
    required this.form,
    required this.removable,
    required this.milestoneHint,
  });
  final int number;
  final GigStageEdit stage;
  final NewGigController form;
  final bool removable;
  final String milestoneHint;

  @override
  Widget build(BuildContext context) {
    final on = stage.milestone;
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 6, 4, 6),
      decoration: BoxDecoration(
        color: context.panel,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: context.outline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            spacing: 6,
            children: [
              Container(
                width: 24,
                height: 24,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: DesignColor.purple.withValues(alpha: .15),
                  shape: BoxShape.circle,
                ),
                child: Text(
                  '$number',
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: DesignColor.purple,
                  ),
                ),
              ),
              Expanded(
                child: _InlineField(
                  value: stage.name,
                  hint: context.tr('individual.new_gig.stage'),
                  bold: true,
                  onChanged: (name) => form.renameStage(stage.id, name),
                ),
              ),
              Tooltip(
                message: milestoneHint,
                child: TmsChip(
                  label: context.tr('individual.new_gig.milestone'),
                  icon: TmsIcons.flag,
                  compact: true,
                  selected: on,
                  color: on ? DesignColor.blue : null,
                  onTap: () => form.toggleMilestone(stage.id),
                ),
              ),
              if (removable)
                IconButton(
                  tooltip: context.tr('individual.new_gig.remove_stage'),
                  visualDensity: VisualDensity.compact,
                  icon: Icon(TmsIcons.delete, size: 16, color: context.muted),
                  onPressed: () => form.removeStage(stage.id),
                ),
            ],
          ),
          for (final task in stage.tasks)
            Row(
              key: ValueKey(task.id),
              spacing: 6,
              children: [
                const SizedBox(width: 9),
                Container(
                  width: 6,
                  height: 6,
                  decoration: BoxDecoration(
                    color: context.muted,
                    shape: BoxShape.circle,
                  ),
                ),
                Expanded(
                  child: _InlineField(
                    value: task.title,
                    hint: context.tr('individual.new_gig.task'),
                    onChanged: (t) => form.renameTask(stage.id, task.id, t),
                  ),
                ),
                _Days(
                  days: task.days,
                  onChanged: (d) => form.taskDays(stage.id, task.id, d),
                ),
                IconButton(
                  tooltip: context.tr('individual.new_gig.remove_task'),
                  visualDensity: VisualDensity.compact,
                  icon: Icon(TmsIcons.close, size: 16, color: context.muted),
                  onPressed: () => form.removeTask(stage.id, task.id),
                ),
              ],
            ),
          _AddTask(onAdd: (title) => form.addTask(stage.id, title)),
        ],
      ),
    );
  }
}
