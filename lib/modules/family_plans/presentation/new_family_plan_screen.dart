import 'package:auto_route/auto_route.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../router/tms_routes.dart';
import '../../../shared/design/design_tokens.dart';
import '../../../shared/design/design_widgets.dart';
import '../../../shared/design/tms_icons.dart';
import '../../../shared/widgets/tms_button.dart';
import '../../../shared/widgets/tms_chip.dart';
import '../../../shared/widgets/tms_form_section.dart';
import '../../../shared/widgets/tms_option_sheet.dart';
import '../../../shared/widgets/tms_picker_box.dart';
import '../../../shared/widgets/tms_text_field.dart';
import '../../family/presentation/widgets/household_sheets.dart';
import '../../projects/application/new_project_controller.dart';
import '../../projects/domain/project_templates.dart';
import '../../projects/presentation/widgets/new_project_template_card.dart';
import '../../tasks/application/individual_task_extras.dart';
import '../application/family_plan_controller.dart';
import '../application/new_family_plan.dart';
import '../domain/family_plan.dart';
import 'widgets/family_plan_feedback.dart';
import '../../../shared/widgets/tms_avatar.dart';

part 'widgets/new_family_plan_parts.dart';
part 'widgets/new_family_plan_stages.dart';
part 'widgets/new_family_plan_steps.dart';

/// The New family plan form, full screen: Simple (one checklist),
/// Intermediate (steps in stages with owners and days) or Advanced (the
/// full project planner), started from a family template or blank.
class NewFamilyPlanScreen extends ConsumerStatefulWidget {
  const NewFamilyPlanScreen({super.key, this.workspaceId, this.template});

  /// The family workspace; the active one when null.
  final String? workspaceId;

  /// The family template key to start from; blank when null.
  final String? template;

  @override
  ConsumerState<NewFamilyPlanScreen> createState() =>
      _NewFamilyPlanScreenState();
}

class _NewFamilyPlanScreenState extends ConsumerState<NewFamilyPlanScreen> {
  final _name = TextEditingController();
  late final String _id =
      widget.workspaceId ?? ref.read(activeWorkspaceIdProvider) ?? '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _pick(widget.template);
    });
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  /// The template's wording in the current language.
  FamilyTemplateText? _text(String? key) {
    final template = familyTemplates.where((t) => t.key == key).firstOrNull;
    if (template == null) return null;
    final steps = template.deliverables.expand((d) => d.tasks).length;
    return (
      name: context.tr('projects.templates.${template.key}.name'),
      stages: [
        for (var i = 0; i < template.deliverables.length; i++)
          context.tr('family_plans.tpl.${template.key}.stage_$i'),
      ],
      steps: [
        for (var i = 0; i < steps; i++)
          context.tr('family_plans.tpl.${template.key}.step_$i'),
      ],
    );
  }

  void _pick(String? key) {
    final form = ref.read(newFamilyPlanProvider(_id).notifier);
    form.pick(key, _text(key));
    final name = ref.read(newFamilyPlanProvider(_id)).name;
    _name.value = TextEditingValue(
      text: name,
      selection: TextSelection.collapsed(offset: name.length),
    );
  }

  Future<void> _pickDate(DateTime? current) async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final chosen = await showDatePicker(
      context: context,
      initialDate: current ?? today,
      firstDate: today,
      lastDate: DateTime(today.year + 5),
      switchToInputEntryModeIcon: const Icon(TmsIcons.keyboard),
      switchToCalendarEntryModeIcon: const Icon(TmsIcons.calendar),
    );
    if (mounted && chosen != null) {
      ref.read(newFamilyPlanProvider(_id).notifier).date(chosen);
    }
  }

  void _openPlanner(String? template) {
    ref.read(newProjectSeedProvider.notifier).set(template);
    context.router.replacePath(TmsRoute.newProject.path);
  }

  Future<void> _create(FamilyPlanController plans, int count) async {
    FocusScope.of(context).unfocus();
    final error = await ref
        .read(newFamilyPlanProvider(_id).notifier)
        .create(live: plans.isLive);
    if (!mounted) return;
    if (error == null) {
      designToast(context, context.plural('family_plans.created', count));
    } else {
      designToast(context, familyPlanError(context, error));
    }
    if (error == null || plans.pending != null) context.router.maybePop();
  }

  @override
  Widget build(BuildContext context) {
    final plans = ref.watch(familyPlanControllerProvider(_id));
    final state = ref.watch(newFamilyPlanProvider(_id));
    final form = ref.read(newFamilyPlanProvider(_id).notifier);
    final live = plans.isLive;
    final picked = form.members(plans.people, live: live);
    final advanced = state.level == FamilyPlanLevel.advanced;
    final kept = state.kept.length;
    return DesignPage(
      title: context.tr('family_plans.new'),
      subtitle: context.tr('family_plans.untick'),
      subtitleBelow: true,
      headerTop: 12,
      gap: DesignSpace.section,
      leading: DesignIcon(
        icon: TmsIcons.close,
        label: context.tr('common.back'),
        onPressed: () => context.router.maybePop(),
      ),
      footer: advanced
          ? null
          : Row(
              spacing: 10,
              children: [
                Expanded(
                  child: TmsButton(
                    label: context.tr('family_plans.cancel'),
                    outlined: true,
                    onPressed: () => context.router.maybePop(),
                  ),
                ),
                Expanded(
                  flex: 2,
                  child: TmsButton(
                    label: context.tr(
                      kept == 0
                          ? 'family_plans.need_steps'
                          : 'family_plans.create',
                    ),
                    busy: plans.busy && !plans.loading,
                    busyLabel: context.tr('family_plans.creating'),
                    onPressed: state.ready && plans.canOpenBuilder
                        ? () => _create(plans, kept)
                        : null,
                  ),
                ),
              ],
            ),
      children: [
        _LevelSwitch(level: state.level, onChanged: form.level),
        TmsFormSection(
          label: context.tr('family_plans.idea'),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final key in [...familyTemplates.map((t) => t.key), null])
                TmsChip(
                  label: key == null
                      ? context.tr('family_plans.blank_idea')
                      : context.tr('projects.templates.$key.name'),
                  icon: templateIcon(
                    familyTemplates
                            .where((t) => t.key == key)
                            .firstOrNull
                            ?.icon ??
                        '',
                  ),
                  selected: state.template == key,
                  onTap: () => _pick(key),
                ),
            ],
          ),
        ),
        if (advanced)
          _AdvancedCard(onOpen: () => _openPlanner(state.template))
        else ...[
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: DesignSpace.label,
            children: [
              TmsTextField(
                label: context.tr('family_plans.plan_name'),
                hideLabel: true,
                controller: _name,
                hint: context.tr('family_plans.name_ph'),
                onChanged: form.name,
              ),
              TmsPickerBox(
                icon: TmsIcons.calendar,
                text: state.date == null
                    ? context.tr('family_plans.when')
                    : DateFormat.yMMMEd(
                        context.locale.toLanguageTag(),
                      ).format(state.date!),
                onTap: () => _pickDate(state.date),
              ),
            ],
          ),
          TmsFormSection(
            label: context.tr('family_plans.members'),
            helper:
                plans.needsReviewer({
                  ...picked,
                  for (final s in state.kept) ?s.owner,
                })
                ? context.tr('family_plans.needs_reviewer')
                : null,
            child: plans.loading
                ? const Center(child: CircularProgressIndicator())
                : plans.loadError != null
                ? FamilyPlanNotice(
                    message: context.tr('family_plans.load_error'),
                    label: context.tr('family_plans.retry'),
                    onPressed: plans.busy ? null : plans.refresh,
                  )
                : _PlanPeople(
                    people: plans.people,
                    picked: picked,
                    live: live,
                    onToggle: (id) =>
                        form.toggleMember(id, plans.people, live: live),
                  ),
          ),
          if (state.level == FamilyPlanLevel.simple)
            _SimpleSteps(state: state, form: form)
          else ...[
            _PlanStages(
              state: state,
              form: form,
              people: plans.people,
              live: live,
            ),
            if (!live)
              TmsTextField(
                label: context.tr('family_plans.budget'),
                hideLabel: true,
                hint: context.tr('family_plans.budget'),
                keyboardType: TextInputType.number,
                onChanged: form.budget,
              ),
          ],
        ],
      ],
    );
  }
}
