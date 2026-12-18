import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import '../../../../shared/design/design_tokens.dart';
import '../../../../shared/design/tms_icons.dart';
import '../../domain/family_plan.dart';
import 'family_plan_feedback.dart';
import '../../../family/presentation/widgets/household_sheets.dart';
import '../../../../shared/widgets/tms_avatar.dart';

class FamilyPlanCard extends StatelessWidget {
  const FamilyPlanCard({
    super.key,
    required this.plan,
    this.onAction,
    this.people = const [],
  });
  final FamilyPlan plan;

  /// Household members, to show step owners' profile photos.
  final List<PlanMember> people;
  final ValueChanged<FamilyPlanStep>? onAction;
  @override
  Widget build(BuildContext c) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: const LinearGradient(
          begin: Alignment.bottomLeft,
          end: Alignment.topRight,
          colors: [Color(0xff203750), Color(0xff242445), Color(0xff44478d)],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: .14),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  c.tr('family_plans.your_plan').toUpperCase(),
                  style: const TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
              ),
              const Spacer(),
              Text(
                c.tr(
                  'family_plans.done_count',
                  namedArgs: {
                    'done': '${plan.completed}',
                    'total': '${plan.total}',
                  },
                ),
                style: TextStyle(color: c.lavender, fontSize: 11),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            plan.title,
            style: const TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w700,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 16),
          TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: plan.progress),
            duration: DesignMotion.fast,
            builder: (c, value, _) => LinearProgressIndicator(
              value: value,
              minHeight: 7,
              color: const Color(0xff2eb4a5),
              backgroundColor: Colors.white24,
              borderRadius: BorderRadius.circular(8),
            ),
          ),
          const SizedBox(height: 8),
          for (final step in plan.steps)
            _PlanStep(
              step: step,
              photo: people
                  .where((p) => p.name == step.owner && p.photo != null)
                  .firstOrNull
                  ?.photo,
              onAction: onAction == null ? null : () => onAction!(step),
            ),
        ],
      ),
    );
  }
}

class _PlanStep extends StatelessWidget {
  const _PlanStep({required this.step, this.onAction, this.photo});
  final FamilyPlanStep step;
  final String? photo;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext c) {
    final toggle = step.action == PlanStepAction.toggle;
    final status = switch (step.status) {
      PlanStepStatus.notStarted => 'family_plans.status_not_started',
      PlanStepStatus.inProgress => 'family_plans.status_in_progress',
      PlanStepStatus.returned => 'family_plans.status_returned',
      PlanStepStatus.submitted => 'family_plans.status_submitted',
      PlanStepStatus.completed => 'family_plans.status_completed',
    };
    final action = switch (step.action) {
      PlanStepAction.start => 'family_plans.action_start',
      PlanStepAction.submit => 'family_plans.action_submit',
      PlanStepAction.approve => 'family_plans.action_approve',
      PlanStepAction.complete => 'family_plans.action_complete',
      PlanStepAction.reopen => 'family_plans.action_reopen',
      _ => null,
    };
    return Container(
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(color: Colors.white.withValues(alpha: .07)),
        ),
      ),
      child: InkWell(
        onTap: toggle ? onAction : null,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 14),
          child: Row(
            children: [
              Semantics(
                checked: step.done,
                child: AnimatedContainer(
                  duration: DesignMotion.fast,
                  width: 29,
                  height: 29,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: step.done ? DesignColor.teal : Colors.transparent,
                    border: Border.all(
                      color: step.done ? DesignColor.teal : Colors.white38,
                      width: 1.5,
                    ),
                  ),
                  child: step.done
                      ? const Icon(
                          TmsIcons.check,
                          size: 17,
                          color: DesignColor.ink,
                        )
                      : null,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      step.title,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: Colors.white,
                      ),
                    ),
                    if (step.owner.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        step.owner,
                        style: TextStyle(color: c.lavender, fontSize: 11),
                      ),
                    ],
                    if (!toggle) ...[
                      const SizedBox(height: 4),
                      Text(
                        c.tr(status),
                        style: TextStyle(color: c.lavender, fontSize: 11),
                      ),
                      if (action != null)
                        TextButton(
                          onPressed: onAction,
                          child: Text(c.tr(action)),
                        ),
                    ],
                  ],
                ),
              ),
              if (step.owner.isNotEmpty) ...[
                const SizedBox(width: 8),
                TmsAvatar(
                  name: step.owner,
                  photo: photo,
                  initials: familyPlanInitials(step.owner, isLive: !toggle),
                  size: 28,
                  color: householdColor(step.owner),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
