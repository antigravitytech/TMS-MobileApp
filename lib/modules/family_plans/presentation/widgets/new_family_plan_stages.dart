part of '../new_family_plan_screen.dart';

/// Intermediate plans: numbered stages with editable names, each step with
/// how many days it takes and who does it, and "Add a stage".
class _PlanStages extends StatelessWidget {
  const _PlanStages({
    required this.state,
    required this.form,
    required this.people,
    required this.live,
  });
  final NewFamilyPlanState state;
  final NewFamilyPlan form;
  final List<PlanMember> people;
  final bool live;

  Future<void> _pickOwner(BuildContext context, PlanStepEdit step) async {
    final owner = await showTmsOptionSheet<String>(
      context,
      title: context.tr('family_plans.assign'),
      selected: step.owner ?? '',
      options: [
        (value: '', label: context.tr('family_plans.unassigned')),
        for (final p in people) (value: p.id, label: p.name),
      ],
    );
    if (owner != null) form.stepOwner(step.id, owner.isEmpty ? null : owner);
  }

  @override
  Widget build(BuildContext context) {
    final stages = state.stages;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: DesignSpace.item,
      children: [
        for (final (i, stage) in stages.indexed)
          Container(
            padding: const EdgeInsets.fromLTRB(10, 8, 6, 4),
            decoration: BoxDecoration(
              color: context.panel,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: context.outline),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _StageName(
                  key: ValueKey(('stage', i)),
                  number: i + 1,
                  name: stage,
                  onRename: form.renameStage,
                ),
                for (final step in state.steps.where((s) => s.stage == stage))
                  _StepRow(
                    key: ValueKey(('step', step.id)),
                    step: step,
                    onToggle: () => form.toggleStep(step.id),
                    onRemove: () => form.removeStep(step.id),
                    details: [
                      _Days(
                        days: step.days,
                        onChanged: (days) => form.stepDays(step.id, days),
                      ),
                      _Owner(
                        person: people
                            .where((p) => p.id == step.owner)
                            .firstOrNull,
                        live: live,
                        onTap: () => _pickOwner(context, step),
                      ),
                    ],
                  ),
                _AddStep(onAdd: (title) => form.addStep(title, stage)),
              ],
            ),
          ),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: () => form.addStep(
              context.tr('family_plans.add_step'),
              context.tr(
                'family_plans.stage_name',
                namedArgs: {'n': '${stages.length + 1}'},
              ),
            ),
            icon: const Icon(TmsIcons.add, size: 18),
            label: Text(context.tr('family_plans.add_stage')),
          ),
        ),
      ],
    );
  }
}

/// A stage's number and its editable name.
class _StageName extends StatefulWidget {
  const _StageName({
    super.key,
    required this.number,
    required this.name,
    required this.onRename,
  });
  final int number;
  final String name;

  /// Renames the stage from its last saved name to the typed one.
  final void Function(String from, String to) onRename;

  @override
  State<_StageName> createState() => _StageNameState();
}

class _StageNameState extends State<_StageName> {
  late final _text = TextEditingController(text: widget.name);

  /// The name last saved. Keystrokes can arrive before the rebuild that
  /// would pass the new name in, so each rename starts from this.
  late String _saved = widget.name;

  @override
  void didUpdateWidget(_StageName old) {
    super.didUpdateWidget(old);
    if (widget.name != _saved) {
      _saved = widget.name;
      _text.text = widget.name;
    }
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Row(
    spacing: 8,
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
          '${widget.number}',
          style: const TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w700,
            color: DesignColor.purple,
          ),
        ),
      ),
      Expanded(
        child: TextField(
          controller: _text,
          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
          decoration: InputDecoration(
            hintText: context.tr('family_plans.stage'),
            border: InputBorder.none,
            isDense: true,
            contentPadding: const EdgeInsets.symmetric(vertical: 10),
          ),
          onChanged: (to) {
            widget.onRename(_saved, to);
            _saved = to;
          },
        ),
      ),
    ],
  );
}

/// How long a step takes: − n days +.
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

/// Who does a step: their avatar, or a + when nobody has been picked.
class _Owner extends StatelessWidget {
  const _Owner({required this.person, required this.live, required this.onTap});
  final PlanMember? person;
  final bool live;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: person?.name ?? context.tr('family_plans.assign'),
    child: InkWell(
      onTap: onTap,
      customBorder: const CircleBorder(),
      child: person == null
          ? Container(
              width: 28,
              height: 28,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: DesignColor.purple.withValues(alpha: .15),
              ),
              child: const Icon(
                TmsIcons.add,
                size: 15,
                color: DesignColor.purple,
              ),
            )
          : TmsAvatar(
              name: person!.name,
              photo: person!.photo,
              initials: familyPlanInitials(person!.name, isLive: live),
              color: householdColor(person!.name),
              size: 28,
            ),
    ),
  );
}
