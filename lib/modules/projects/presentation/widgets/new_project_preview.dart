import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/design/design_tokens.dart';
import '../../../../shared/design/design_widgets.dart';
import '../../../../shared/design/tms_icons.dart';
import '../../application/new_project_controller.dart';
import '../../domain/project_wizard.dart';
import 'new_project_steps.dart';

part 'new_project_preview_parts.dart';

/// Step 5: what will be created, with its timeline, before publishing.
class PreviewStep extends ConsumerWidget {
  const PreviewStep({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final draft = ref.watch(newProjectProvider);
    final n = ref.read(newProjectProvider.notifier);
    final t = draft.template;
    if (t == null) return const SizedBox.shrink();
    final built = n.preview(templateName(context, t));
    if (built == null) return const SizedBox.shrink();
    final late = built.lateBy(draft.due);
    void edit() => n.goTo(NewProjectStep.customise);
    final summary = draft.outcome.trim().isNotEmpty
        ? draft.outcome.trim()
        : t.blank
        ? context.tr('projects.wizard.blank_preview')
        : context.tr('projects.templates.${t.key}.purpose');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: DesignSpace.item,
      children: [
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: context.outline),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Color.alphaBlend(
                  DesignColor.purple.withValues(alpha: .18),
                  context.panel,
                ),
                context.panel,
              ],
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 6,
            children: [
              Wrap(
                spacing: 6,
                children: [
                  _Pill(context.tr('project.mode.${t.mode}'), DesignColor.teal),
                  if (draft.customised)
                    _Pill(
                      context.tr('projects.wizard.customised'),
                      DesignColor.purple,
                    ),
                ],
              ),
              Text(
                draft.name.trim(),
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -.3,
                ),
              ),
              Text(
                summary,
                style: TextStyle(color: context.muted, height: 1.45),
              ),
              TextButton.icon(
                onPressed: edit,
                icon: const Icon(TmsIcons.edit, size: 16),
                label: Text(context.tr('projects.wizard.edit_template')),
                style: TextButton.styleFrom(
                  foregroundColor: context.lavender,
                  padding: EdgeInsets.zero,
                ),
              ),
            ],
          ),
        ),
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          childAspectRatio: 2.3,
          children: [
            _Stat(
              TmsIcons.checkSquare,
              context.tr('projects.wizard.pv_deliverables'),
              '${built.deliverableCount}',
            ),
            _Stat(
              TmsIcons.list,
              context.tr('projects.wizard.pv_tasks'),
              '${built.taskCount}',
            ),
            _Stat(
              TmsIcons.timer,
              context.tr('projects.wizard.pv_days'),
              '${built.workingDays}',
            ),
            _Stat(
              TmsIcons.flag,
              context.tr('projects.wizard.pv_finish'),
              wizardDay(context, built.finish),
            ),
          ],
        ),
        if (late > 0)
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: DesignColor.amber.withValues(alpha: .1),
              border: Border.all(
                color: DesignColor.amber.withValues(alpha: .35),
              ),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 4,
              children: [
                Row(
                  spacing: 8,
                  children: [
                    const Icon(
                      TmsIcons.warning,
                      size: 18,
                      color: DesignColor.amber,
                    ),
                    Expanded(
                      child: Text(
                        context.tr('projects.wizard.too_early_title'),
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ],
                ),
                Text(
                  context.plural(
                    'projects.wizard.too_early_body',
                    late,
                    namedArgs: {
                      'due': wizardDay(context, draft.due!),
                      'finish': wizardDay(context, built.finish),
                    },
                  ),
                  style: TextStyle(color: context.muted, height: 1.4),
                ),
                TextButton(
                  onPressed: edit,
                  style: TextButton.styleFrom(padding: EdgeInsets.zero),
                  child: Text(context.tr('projects.wizard.adjust')),
                ),
              ],
            ),
          ),
        _Section(
          title: context.tr('projects.wizard.pv_dates'),
          child: Column(
            spacing: 8,
            children: [
              _Line(
                context.tr('projects.wizard.pv_owner'),
                personName(ref, draft.owner),
              ),
              _Line(
                context.tr('projects.wizard.pv_accepts'),
                personName(ref, draft.accept),
              ),
              _Line(
                context.tr('projects.wizard.start'),
                wizardDay(context, built.start),
              ),
              if (draft.due != null)
                _Line(
                  context.tr('projects.wizard.pv_needed'),
                  wizardDay(context, draft.due!),
                ),
            ],
          ),
        ),
        _Section(
          title: context.tr('projects.wizard.pv_timeline'),
          child: _Timeline(
            built: built,
            names: {for (final d in t.deliverables) d.key: d.name.trim()},
          ),
        ),
        _Section(
          title: context.plural(
            'projects.wizard.pv_automations',
            t.automations.length,
          ),
          child: Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final a in t.automations) _Pill(a, context.muted),
              if (t.automations.isEmpty)
                DesignLabel(context.tr('projects.wizard.none')),
            ],
          ),
        ),
        _Section(
          title: context.plural('projects.wizard.pv_risks', t.risks.length),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 4,
            children: [
              for (final r in t.risks)
                if (r.title.trim().isNotEmpty)
                  Text(
                    '• ${r.title.trim()}',
                    style: const TextStyle(height: 1.4),
                  ),
              if (t.risks.isEmpty)
                DesignLabel(context.tr('projects.wizard.none')),
            ],
          ),
        ),
        DesignLabel(context.tr('projects.wizard.pv_note')),
      ],
    );
  }
}
