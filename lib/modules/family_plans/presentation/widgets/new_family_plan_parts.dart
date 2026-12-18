part of '../new_family_plan_screen.dart';

/// Simple, Intermediate or Advanced in a boxed track, with what each means.
class _LevelSwitch extends StatelessWidget {
  const _LevelSwitch({required this.level, required this.onChanged});
  final FamilyPlanLevel level;
  final ValueChanged<FamilyPlanLevel> onChanged;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: DesignSpace.label,
    children: [
      Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: context.panel,
          border: Border.all(color: context.outline),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          children: [
            for (final option in FamilyPlanLevel.values)
              Expanded(
                child: Semantics(
                  button: true,
                  selected: option == level,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => onChanged(option),
                    child: AnimatedContainer(
                      duration: DesignMotion.fast,
                      height: 38,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: option == level
                            ? context.raised
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        context.tr('family_plans.mode${option.index}'),
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: option == level
                              ? context.foreground
                              : context.muted,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
      AnimatedSwitcher(
        duration: DesignMotion.fast,
        child: Text(
          context.tr('family_plans.mode_detail${level.index}'),
          key: ValueKey(level),
          style: TextStyle(fontSize: 12, color: context.muted),
        ),
      ),
    ],
  );
}

/// Advanced plans go through the full project planner.
class _AdvancedCard extends StatelessWidget {
  const _AdvancedCard({required this.onOpen});
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(20),
    decoration: BoxDecoration(
      color: DesignColor.purple.withValues(alpha: .08),
      borderRadius: BorderRadius.circular(20),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: DesignSpace.item,
      children: [
        const ExcludeSemantics(
          child: Text('🧭', style: TextStyle(fontSize: 34)),
        ),
        Text(
          context.tr('family_plans.advanced_body'),
          style: TextStyle(fontSize: 13.5, height: 1.45, color: context.muted),
        ),
        TmsButton(
          label: context.tr('family_plans.open_advanced'),
          trailingIcon: TmsIcons.arrowForward,
          onPressed: onOpen,
        ),
      ],
    ),
  );
}

/// "Who's in?": household avatars, ticked when picked.
class _PlanPeople extends StatelessWidget {
  const _PlanPeople({
    required this.people,
    required this.picked,
    required this.live,
    required this.onToggle,
  });
  final List<PlanMember> people;
  final Set<String> picked;
  final bool live;
  final ValueChanged<String> onToggle;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 12,
    runSpacing: 12,
    children: [
      for (final person in people)
        Builder(
          builder: (context) {
            final on = picked.contains(person.id);
            return Semantics(
              button: true,
              selected: on,
              label: person.name,
              excludeSemantics: true,
              child: GestureDetector(
                onTap: () => onToggle(person.id),
                child: SizedBox(
                  width: 56,
                  child: Column(
                    spacing: 4,
                    children: [
                      Stack(
                        clipBehavior: Clip.none,
                        children: [
                          AnimatedContainer(
                            duration: DesignMotion.fast,
                            padding: const EdgeInsets.all(3),
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: on
                                    ? DesignColor.purple
                                    : Colors.transparent,
                                width: 2,
                              ),
                            ),
                            child: Opacity(
                              opacity: on ? 1 : .6,
                              child: TmsAvatar(
                                name: person.name,
                                photo: person.photo,
                                initials: familyPlanInitials(
                                  person.name,
                                  isLive: live,
                                ),
                                color: householdColor(person.name),
                                size: 40,
                              ),
                            ),
                          ),
                          if (on)
                            Positioned(
                              right: -2,
                              bottom: -2,
                              child: Container(
                                width: 20,
                                height: 20,
                                decoration: BoxDecoration(
                                  color: DesignColor.purple,
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: context.background,
                                    width: 2,
                                  ),
                                ),
                                child: const Icon(
                                  TmsIcons.check,
                                  size: 11,
                                  color: DesignColor.ink,
                                ),
                              ),
                            ),
                        ],
                      ),
                      Text(
                        person.name.split(' ').first,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 11.5, color: context.muted),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
    ],
  );
}
