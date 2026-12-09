part of '../new_gig_screen.dart';

/// "Stages and tasks": numbered stages with editable names, a Milestone
/// toggle, tasks with how many days each takes, "Add a task" and "Add
/// stage".
class _GigStages extends StatelessWidget {
  const _GigStages({
    required this.state,
    required this.form,
    required this.stageName,
  });
  final NewGigState state;
  final NewGigController form;
  final String Function(int n) stageName;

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
  });
  final int number;
  final GigStageEdit stage;
  final NewGigController form;
  final bool removable;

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
                message: context.tr('individual.new_gig.milestone_hint'),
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

/// A borderless field with its own controller, so rebuilds keep the typing.
class _InlineField extends StatefulWidget {
  const _InlineField({
    required this.value,
    required this.hint,
    required this.onChanged,
    this.bold = false,
  });
  final String value, hint;
  final ValueChanged<String> onChanged;
  final bool bold;

  @override
  State<_InlineField> createState() => _InlineFieldState();
}

class _InlineFieldState extends State<_InlineField> {
  late final _text = TextEditingController(text: widget.value);

  @override
  void didUpdateWidget(_InlineField old) {
    super.didUpdateWidget(old);
    if (widget.value != _text.text) _text.text = widget.value;
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => TextField(
    controller: _text,
    style: TextStyle(
      fontSize: 14,
      fontWeight: widget.bold ? FontWeight.w600 : FontWeight.w400,
    ),
    decoration: InputDecoration(
      hintText: widget.hint,
      border: InputBorder.none,
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(vertical: 10),
    ),
    onChanged: widget.onChanged,
  );
}

/// "Add a task": typing then Enter adds it to the stage.
class _AddTask extends StatefulWidget {
  const _AddTask({required this.onAdd});
  final ValueChanged<String> onAdd;

  @override
  State<_AddTask> createState() => _AddTaskState();
}

class _AddTaskState extends State<_AddTask> {
  final _text = TextEditingController();
  final _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    // Like the web, leaving the field adds what was typed.
    _focus.addListener(() {
      if (!_focus.hasFocus) _add(keepFocus: false);
    });
  }

  @override
  void dispose() {
    _text.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _add({bool keepFocus = true}) {
    final title = _text.text.trim();
    if (title.isEmpty) return;
    widget.onAdd(title);
    _text.clear();
    if (keepFocus) _focus.requestFocus();
  }

  @override
  Widget build(BuildContext context) => Row(
    spacing: 6,
    children: [
      const SizedBox(width: 4),
      Icon(TmsIcons.add, size: 16, color: context.muted),
      Expanded(
        child: TextField(
          controller: _text,
          focusNode: _focus,
          style: const TextStyle(fontSize: 14),
          textInputAction: TextInputAction.done,
          decoration: InputDecoration(
            hintText: context.tr('individual.new_gig.add_task'),
            border: InputBorder.none,
            isDense: true,
            contentPadding: const EdgeInsets.symmetric(vertical: 12),
          ),
          onSubmitted: (_) => _add(),
        ),
      ),
    ],
  );
}

/// How long a task takes: − n days +, from 1 to 60.
class _Days extends StatelessWidget {
  const _Days({required this.days, required this.onChanged});
  final int days;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    Widget button(IconData icon, String label, int to, bool enabled) =>
        Semantics(
          button: true,
          label: label,
          child: InkWell(
            onTap: enabled ? () => onChanged(to) : null,
            customBorder: const CircleBorder(),
            child: SizedBox.square(
              dimension: 28,
              child: Icon(
                icon,
                size: 13,
                color: enabled ? context.foreground : context.muted,
              ),
            ),
          ),
        );
    return Container(
      decoration: BoxDecoration(
        color: context.background.withValues(alpha: .6),
        borderRadius: BorderRadius.circular(30),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          button(
            TmsIcons.minus,
            context.tr('family_plans.fewer_days'),
            days - 1,
            days > 1,
          ),
          SizedBox(
            width: 50,
            child: Text(
              context.plural('family_plans.days', days),
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 11.5,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
          ),
          button(
            TmsIcons.add,
            context.tr('family_plans.more_days'),
            days + 1,
            days < 60,
          ),
        ],
      ),
    );
  }
}
