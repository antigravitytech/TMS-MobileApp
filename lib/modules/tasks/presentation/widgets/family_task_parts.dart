part of '../family_task_form.dart';

Color _tone(BuildContext context, FamilyTaskKind kind) => switch (kind) {
  FamilyTaskKind.chore => DesignColor.green,
  FamilyTaskKind.homework => DesignColor.blue,
  FamilyTaskKind.errand => DesignColor.amber,
  FamilyTaskKind.reminder => context.lavender,
};

/// Chore, Homework, Errand or Reminder, as four emoji tiles.
class _KindTiles extends StatelessWidget {
  const _KindTiles({required this.kind, required this.onChanged});
  final FamilyTaskKind kind;
  final ValueChanged<FamilyTaskKind> onChanged;

  @override
  Widget build(BuildContext context) => Row(
    spacing: 8,
    children: [
      for (final k in FamilyTaskKind.values)
        Expanded(child: _kindTile(context, k, selected: k == kind)),
    ],
  );

  Widget _kindTile(
    BuildContext context,
    FamilyTaskKind k, {
    required bool selected,
  }) {
    final tone = _tone(context, k);
    return Semantics(
      button: true,
      selected: selected,
      child: GestureDetector(
        onTap: () => onChanged(k),
        child: AnimatedContainer(
          duration: DesignMotion.fast,
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            color: selected ? tone.withValues(alpha: .14) : Colors.transparent,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: selected ? tone : Colors.transparent,
              width: 1.5,
            ),
          ),
          child: Column(
            spacing: 4,
            children: [
              // Pops in with a small twist when picked.
              TweenAnimationBuilder<double>(
                key: ValueKey(selected),
                tween: Tween(begin: selected ? 0 : 1, end: 1),
                duration: DesignMotion.object,
                curve: Curves.elasticOut,
                builder: (context, t, child) => Transform.rotate(
                  angle: (1 - t) * -.26,
                  child: Transform.scale(scale: .6 + .4 * t, child: child),
                ),
                child: Text(k.emoji, style: const TextStyle(fontSize: 26)),
              ),
              Text(
                context.tr('family_task.kind.${k.name}'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w500,
                  color: selected ? tone : context.muted,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Everyone who can be given the task; several can be picked.
class _FamilyPeople extends StatelessWidget {
  const _FamilyPeople({
    required this.people,
    required this.selected,
    required this.meId,
    required this.onToggle,
  });
  final List<TaskPerson> people;
  final Set<String> selected;
  final String meId;
  final ValueChanged<String> onToggle;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 12,
    runSpacing: 12,
    children: [
      for (final p in people)
        _person(context, p, picked: selected.contains(p.id)),
    ],
  );

  Widget _person(BuildContext context, TaskPerson p, {required bool picked}) {
    final name = p.id == meId ? context.tr('family_task.you') : p.firstName;
    return Semantics(
      button: true,
      selected: picked,
      label: name,
      child: GestureDetector(
        onTap: () => onToggle(p.id),
        child: SizedBox(
          width: 64,
          child: Column(
            spacing: 4,
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  AnimatedScale(
                    scale: picked ? 1.08 : 1,
                    duration: DesignMotion.fast,
                    curve: Curves.easeOutBack,
                    child: AnimatedOpacity(
                      opacity: picked ? 1 : .7,
                      duration: DesignMotion.fast,
                      child: AnimatedContainer(
                        duration: DesignMotion.fast,
                        width: 48,
                        height: 48,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: context.raised,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: picked
                                ? DesignColor.purple
                                : Colors.transparent,
                            width: 3,
                            strokeAlign: BorderSide.strokeAlignOutside,
                          ),
                        ),
                        child: ExcludeSemantics(
                          child: Text(
                            kitPerson(p.name).$1,
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: context.foreground,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    right: -4,
                    bottom: -4,
                    child: AnimatedScale(
                      scale: picked ? 1 : 0,
                      duration: DesignMotion.fast,
                      curve: Curves.easeOutBack,
                      child: Container(
                        width: 20,
                        height: 20,
                        decoration: BoxDecoration(
                          color: DesignColor.purple,
                          shape: BoxShape.circle,
                          border: Border.all(color: context.panel, width: 2),
                        ),
                        child: const Icon(
                          TmsIcons.check,
                          size: 12,
                          color: DesignColor.ink,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              ExcludeSemantics(
                child: Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11.5,
                    color: picked ? context.foreground : context.muted,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Homework only: whether a parent approves it before it counts.
class _ParentCheck extends StatelessWidget {
  const _ParentCheck({required this.value, required this.onChanged});
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: DesignColor.blue.withValues(alpha: .08),
      borderRadius: BorderRadius.circular(14),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 12,
      children: [
        const Padding(
          padding: EdgeInsets.only(top: 2),
          child: Icon(TmsIcons.shieldTick, size: 20, color: DesignColor.blue),
        ),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                context.tr('family_task.check'),
                style: const TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w500,
                ),
              ),
              Text(
                context.tr('family_task.check_hint'),
                style: TextStyle(fontSize: 12, color: context.muted),
              ),
            ],
          ),
        ),
        Switch.adaptive(
          value: value,
          onChanged: onChanged,
          activeTrackColor: DesignColor.purple,
        ),
      ],
    ),
  );
}
