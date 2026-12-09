import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/design/design_tokens.dart';
import '../../../../shared/design/design_widgets.dart';
import '../../../../shared/design/tms_icons.dart';
import '../../../../shared/kit/kit_controls.dart';
import '../../../../shared/widgets/tms_chip.dart';
import '../../../../shared/widgets/tms_form_section.dart';
import '../../application/new_project_controller.dart';
import '../../application/new_project_editing.dart';
import '../../domain/project_templates.dart';
import '../../domain/project_wizard.dart';
import 'new_project_deliverable.dart';

part 'new_project_customise_parts.dart';

enum _Tab { work, roles, risks, automations }

/// The localized text of a template issue.
String templateIssueText(BuildContext context, TemplateIssue issue) =>
    context.tr('projects.wizard.issue.${issue.key}', namedArgs: issue.args);

/// Step 3: the project's own copy of the template, to rename, remove or
/// add anything before it's created.
class CustomiseStep extends ConsumerStatefulWidget {
  const CustomiseStep({super.key});
  @override
  ConsumerState<CustomiseStep> createState() => _CustomiseStepState();
}

class _CustomiseStepState extends ConsumerState<CustomiseStep> {
  var _tab = _Tab.work;
  String? _open;

  @override
  Widget build(BuildContext context) {
    final draft = ref.watch(newProjectProvider);
    final n = ref.read(newProjectProvider.notifier);
    final t = draft.template;
    if (t == null) return const SizedBox.shrink();
    final level = modeLevel(t.mode);
    final tabs = [
      _Tab.work,
      _Tab.roles,
      if (level >= 1) _Tab.risks,
      _Tab.automations,
    ];
    final tab = tabs.contains(_tab) ? _tab : _Tab.work;
    final open = _open ?? t.deliverables.firstOrNull?.key;
    final count = {
      _Tab.work: t.deliverables.length,
      _Tab.roles: t.roles.length,
      _Tab.risks: t.risks.length,
      _Tab.automations: t.automations.length,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: DesignSpace.section,
      children: [
        Container(
          padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
          decoration: BoxDecoration(
            color: DesignColor.purple.withValues(alpha: .1),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Row(
            spacing: 10,
            children: [
              Icon(TmsIcons.edit, size: 18, color: context.lavender),
              Expanded(
                child: Text(
                  context.tr(
                    draft.customised
                        ? 'projects.wizard.editing'
                        : 'projects.wizard.intro',
                  ),
                  style: const TextStyle(fontSize: 13, height: 1.4),
                ),
              ),
              if (draft.customised)
                TextButton(
                  onPressed: n.reset,
                  child: Text(context.tr('projects.wizard.reset')),
                ),
            ],
          ),
        ),
        TmsFormSection(
          label: context.tr('projects.wizard.detail_level'),
          helper: context.tr('projects.wizard.mode_help.${t.mode}'),
          child: KitSegment<String>(
            values: planModes,
            selected: t.mode,
            label: (m) => context.tr('project.mode.$m'),
            onChanged: n.setMode,
          ),
        ),
        TmsChipRow(
          padding: 0,
          children: [
            for (final x in tabs)
              TmsChip(
                label: context.tr('projects.wizard.tab.${x.name}'),
                count: count[x],
                selected: tab == x,
                onTap: () => setState(() => _tab = x),
              ),
          ],
        ),
        ...switch (tab) {
          _Tab.work => [
            for (final (i, d) in t.deliverables.indexed)
              DeliverableEditor(
                key: ValueKey(d.key),
                index: i,
                template: t,
                open: open == d.key,
                onToggle: () =>
                    setState(() => _open = open == d.key ? '' : d.key),
                onOpen: (key) => setState(() => _open = key),
              ),
            OutlinedButton.icon(
              onPressed: () => setState(() => _open = n.addDeliverable()),
              icon: const Icon(TmsIcons.add, size: 18),
              label: Text(context.tr('projects.wizard.add_deliverable')),
            ),
          ],
          _Tab.roles => [_Roles(template: t)],
          _Tab.risks => [_Risks(template: t)],
          _Tab.automations => [_Automations(template: t)],
        },
        if (draft.issues.isNotEmpty)
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: DesignColor.red.withValues(alpha: .1),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 4,
              children: [
                for (final issue in draft.issues.take(3))
                  Text(
                    '• ${templateIssueText(context, issue)}',
                    style: const TextStyle(
                      color: DesignColor.red,
                      fontSize: 13,
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

InputDecoration _inline(BuildContext context, String hint) => InputDecoration(
  isDense: true,
  hintText: hint,
  filled: true,
  fillColor: context.raised,
  border: OutlineInputBorder(
    borderRadius: BorderRadius.circular(12),
    borderSide: BorderSide.none,
  ),
);

class _Roles extends ConsumerWidget {
  const _Roles({required this.template});
  final ProjectTemplate template;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final n = ref.read(newProjectProvider.notifier);
    final t = template;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 10,
      children: [
        DesignLabel(context.tr('projects.wizard.roles_hint')),
        for (final (i, role) in t.roles.indexed)
          Row(
            spacing: 8,
            children: [
              Expanded(
                child: TextFormField(
                  key: ValueKey('role-$i-${t.roles.length}'),
                  initialValue: role,
                  decoration:
                      _inline(
                        context,
                        context.tr('projects.wizard.role_name'),
                      ).copyWith(
                        helperText: context.plural(
                          'projects.wizard.used_by',
                          t.deliverables.where((d) => d.role == role).length,
                        ),
                      ),
                  onChanged: (v) => n.renameRole(t.roles[i], v),
                ),
              ),
              IconButton(
                tooltip: context.tr('projects.wizard.remove_role'),
                onPressed: t.roles.length > 1 ? () => n.removeRole(role) : null,
                icon: const Icon(TmsIcons.delete, size: 20),
              ),
            ],
          ),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: TextButton.icon(
            onPressed: () => n.addRole(
              context.tr(
                'projects.wizard.new_role',
                namedArgs: {'n': '${t.roles.length + 1}'},
              ),
            ),
            icon: const Icon(TmsIcons.add, size: 18),
            label: Text(context.tr('projects.wizard.add_role')),
          ),
        ),
      ],
    );
  }
}
