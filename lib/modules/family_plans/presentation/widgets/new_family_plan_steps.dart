part of '../new_family_plan_screen.dart';

/// Simple plans: one checklist, with an "Add a step" line.
class _SimpleSteps extends StatelessWidget {
  const _SimpleSteps({required this.state, required this.form});
  final NewFamilyPlanState state;
  final NewFamilyPlan form;

  @override
  Widget build(BuildContext context) => TmsFormSection(
    label: context.tr('family_plans.steps'),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final step in state.steps)
          _StepRow(
            key: ValueKey(step.id),
            step: step,
            onToggle: () => form.toggleStep(step.id),
            onRemove: () => form.removeStep(step.id),
          ),
        _AddStep(
          onAdd: (title) => form.addStep(
            title,
            state.stages.firstOrNull ??
                context.tr('family_plans.stage_name', namedArgs: {'n': '1'}),
          ),
        ),
      ],
    ),
  );
}

/// A step: its tick box, its title and a remove button, with any [details]
/// (days and owner) on a line of their own below the title so the title
/// keeps the full width on a phone.
class _StepRow extends StatelessWidget {
  const _StepRow({
    super.key,
    required this.step,
    required this.onToggle,
    required this.onRemove,
    this.details = const [],
  });
  final PlanStepEdit step;
  final VoidCallback onToggle, onRemove;
  final List<Widget> details;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 2),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _titleRow(context),
        if (details.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(left: 40, bottom: 6),
            child: Row(spacing: 8, children: details),
          ),
      ],
    ),
  );

  Widget _titleRow(BuildContext context) => Row(
    spacing: 8,
    children: [
      Semantics(
        checked: step.on,
        label: step.title,
        excludeSemantics: true,
        child: InkWell(
          onTap: onToggle,
          borderRadius: BorderRadius.circular(8),
          child: Padding(
            padding: const EdgeInsets.all(6),
            child: AnimatedContainer(
              duration: DesignMotion.fast,
              width: 20,
              height: 20,
              decoration: BoxDecoration(
                color: step.on ? DesignColor.purple : Colors.transparent,
                borderRadius: BorderRadius.circular(6),
                border: Border.all(
                  color: step.on ? DesignColor.purple : context.outline,
                  width: 1.5,
                ),
              ),
              child: step.on
                  ? const Icon(TmsIcons.check, size: 13, color: DesignColor.ink)
                  : null,
            ),
          ),
        ),
      ),
      Expanded(
        child: GestureDetector(
          onTap: onToggle,
          child: Text(
            step.title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 13.5,
              color: step.on ? context.foreground : context.muted,
              decoration: step.on ? null : TextDecoration.lineThrough,
            ),
          ),
        ),
      ),
      IconButton(
        onPressed: onRemove,
        tooltip: context.tr('family_plans.remove_step'),
        visualDensity: VisualDensity.compact,
        icon: Icon(TmsIcons.close, size: 15, color: context.muted),
      ),
    ],
  );
}

/// An inline "Add a step" input; Enter adds the step and clears it.
class _AddStep extends StatefulWidget {
  const _AddStep({required this.onAdd});
  final ValueChanged<String> onAdd;

  @override
  State<_AddStep> createState() => _AddStepState();
}

class _AddStepState extends State<_AddStep> {
  final _text = TextEditingController();
  final _focus = FocusNode();

  @override
  void dispose() {
    _text.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(left: 6),
    child: Row(
      spacing: 10,
      children: [
        Icon(TmsIcons.add, size: 18, color: context.muted),
        Expanded(
          child: TextField(
            controller: _text,
            focusNode: _focus,
            textInputAction: TextInputAction.done,
            style: const TextStyle(fontSize: 13.5),
            decoration: InputDecoration(
              hintText: context.tr('family_plans.add_step'),
              hintStyle: TextStyle(color: context.muted, fontSize: 13.5),
              border: InputBorder.none,
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(vertical: 12),
            ),
            onSubmitted: (title) {
              widget.onAdd(title);
              _text.clear();
              if (title.trim().isNotEmpty) _focus.requestFocus();
            },
          ),
        ),
      ],
    ),
  );
}
