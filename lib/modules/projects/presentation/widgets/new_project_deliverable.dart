import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/design/design_tokens.dart';
import '../../../../shared/design/tms_icons.dart';
import '../../../../shared/widgets/tms_chip.dart';
import '../../../../shared/widgets/tms_form_section.dart';
import '../../../../shared/widgets/tms_text_field.dart';
import '../../application/new_project_controller.dart';
import '../../application/new_project_editing.dart';
import '../../domain/project_templates.dart';

part 'new_project_deliverable_parts.dart';

/// One deliverable on the Customise step: a summary that opens into its
/// fields and tasks.
class DeliverableEditor extends ConsumerWidget {
  const DeliverableEditor({
    super.key,
    required this.index,
    required this.template,
    required this.open,
    required this.onToggle,
    required this.onOpen,
  });
  final int index;
  final ProjectTemplate template;
  final bool open;
  final VoidCallback onToggle;

  /// Opens another deliverable, such as a new copy.
  final ValueChanged<String> onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final d = template.deliverables[index];
    final n = ref.read(newProjectProvider.notifier);
    final level = modeLevel(template.mode);
    final name = d.name.trim().isEmpty
        ? context.tr('projects.wizard.untitled')
        : d.name.trim();
    final others = [
      for (final o in template.deliverables)
        if (o.key != d.key) o,
    ];
    return AnimatedContainer(
      duration: DesignMotion.duration(context, DesignMotion.fast),
      decoration: BoxDecoration(
        color: context.panel,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: open
              ? DesignColor.purple.withValues(alpha: .6)
              : context.outline,
        ),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            InkWell(
              onTap: onToggle,
              borderRadius: BorderRadius.circular(18),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
                child: Row(
                  spacing: 12,
                  children: [
                    CircleAvatar(
                      radius: 14,
                      backgroundColor: DesignColor.purple.withValues(
                        alpha: .18,
                      ),
                      child: Text(
                        '${index + 1}',
                        style: TextStyle(
                          color: context.lavender,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: 2,
                        children: [
                          Text(
                            name,
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            context.plural(
                              'projects.wizard.collapsed',
                              d.tasks.length,
                              namedArgs: {'role': d.role, 'days': '${d.days}'},
                            ),
                            style: TextStyle(
                              color: context.muted,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (d.milestone != null)
                      Icon(TmsIcons.flag, size: 16, color: DesignColor.amber),
                    AnimatedRotation(
                      turns: open ? .5 : 0,
                      duration: DesignMotion.duration(
                        context,
                        DesignMotion.fast,
                      ),
                      child: Icon(TmsIcons.chevronDown, color: context.muted),
                    ),
                  ],
                ),
              ),
            ),
            AnimatedSize(
              duration: DesignMotion.duration(context, DesignMotion.fast),
              curve: DesignMotion.curve,
              alignment: Alignment.topCenter,
              child: !open
                  ? const SizedBox(width: double.infinity)
                  : Padding(
                      padding: const EdgeInsets.fromLTRB(14, 4, 14, 14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        spacing: DesignSpace.field,
                        children: [
                          TmsTextField(
                            key: ValueKey('name-${d.key}'),
                            label: context.tr('projects.wizard.del_name'),
                            hint: context.tr('projects.wizard.del_ph'),
                            initialValue: d.name,
                            onChanged: (v) => n.updateDeliverable(
                              d.key,
                              (x) => x.copyWith(name: v),
                            ),
                          ),
                          TmsFormSection(
                            label: context.tr('projects.wizard.done_by'),
                            child: Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                for (final role in template.roles)
                                  TmsChip(
                                    label: role,
                                    compact: true,
                                    selected: d.role == role,
                                    onTap: () => n.updateDeliverable(
                                      d.key,
                                      (x) => x.copyWith(role: role),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          if (level >= 1)
                            TmsTextField(
                              key: ValueKey('phase-${d.key}'),
                              label: context.tr('projects.wizard.phase'),
                              hint: context.tr('projects.wizard.phase_ph'),
                              initialValue: d.phase ?? '',
                              onChanged: (v) => n.updateDeliverable(
                                d.key,
                                (x) => x.copyWith(
                                  phase: () => v.trim().isEmpty ? null : v,
                                ),
                              ),
                            ),
                          TmsTextField(
                            key: ValueKey('accept-${d.key}'),
                            label: context.tr('projects.wizard.accept_when'),
                            hint: context.tr('projects.wizard.accept_ph'),
                            initialValue: d.accept,
                            minLines: 2,
                            maxLines: 4,
                            onChanged: (v) => n.updateDeliverable(
                              d.key,
                              (x) => x.copyWith(accept: v),
                            ),
                          ),
                          _MilestoneField(deliverable: d),
                          if (others.isNotEmpty)
                            TmsFormSection(
                              label: context.tr('projects.wizard.after'),
                              helper: context.tr(
                                d.after.isEmpty
                                    ? 'projects.wizard.parallel'
                                    : 'projects.wizard.after_hint',
                              ),
                              child: Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: [
                                  for (final o in others)
                                    TmsChip(
                                      label: o.name.trim().isEmpty
                                          ? context.tr(
                                              'projects.wizard.untitled',
                                            )
                                          : o.name.trim(),
                                      compact: true,
                                      selected: d.after.contains(o.key),
                                      onTap: () => n.toggleAfter(d.key, o.key),
                                    ),
                                ],
                              ),
                            ),
                          if (level >= 2)
                            TmsTextField(
                              key: ValueKey('budget-${d.key}'),
                              label: context.tr('projects.wizard.del_budget'),
                              initialValue: d.budget?.round().toString() ?? '',
                              keyboardType: TextInputType.number,
                              onChanged: (v) => n.updateDeliverable(
                                d.key,
                                (x) => x.copyWith(
                                  budget: () => double.tryParse(v.trim()),
                                ),
                              ),
                            ),
                          _Tasks(deliverable: d, hours: level >= 1),
                          _Actions(
                            index: index,
                            count: template.deliverables.length,
                            deliverable: d,
                            onOpen: onOpen,
                          ),
                        ],
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
