import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/design/design_tokens.dart';
import '../../../../shared/design/design_widgets.dart';
import '../../../../shared/design/tms_icons.dart';
import '../../../../shared/widgets/tms_form_section.dart';
import '../../../../shared/widgets/tms_picker_box.dart';
import '../../../../shared/widgets/tms_text_field.dart';
import '../../../workspace/domain/workspace_kind.dart';
import '../../application/new_project_controller.dart';
import '../../domain/project_templates.dart';
import 'new_project_template_card.dart';

/// "Project", "plan" or "gig", for copy that names the thing being made.
String wizardNoun(WorkspaceKind kind) => switch (kind) {
  WorkspaceKind.family => 'plan',
  WorkspaceKind.individual => 'gig',
  _ => 'project',
};

/// A template's display name; empty for a blank project.
String templateName(BuildContext context, ProjectTemplate t) =>
    t.blank ? '' : context.tr('projects.templates.${t.key}.name');

/// A person's name from the workspace list, or the id while it loads.
String personName(WidgetRef ref, String id) =>
    ref
        .watch(projectPeopleProvider)
        .value
        ?.where((p) => p.id == id)
        .firstOrNull
        ?.name ??
    '';

/// Picks a workspace member for an owner, approver or role.
class PersonPicker extends ConsumerWidget {
  const PersonPicker({super.key, required this.value, required this.onPick});
  final String value;
  final ValueChanged<String> onPick;

  Future<void> _open(BuildContext context, WidgetRef ref) async {
    final picked = await designSheet<String>(
      context,
      title: context.tr('projects.wizard.choose_person'),
      builder: (sheet) => Consumer(
        builder: (sheet, ref, _) => switch (ref.watch(projectPeopleProvider)) {
          AsyncValue(value: final people?) => DesignSection(
            children: [
              for (final p in people)
                DesignTile(
                  title: p.name,
                  subtitle: p.detail.isEmpty ? null : p.detail,
                  trailing: p.id == value
                      ? const Icon(TmsIcons.check, color: DesignColor.purple)
                      : null,
                  onTap: () => Navigator.pop(sheet, p.id),
                ),
            ],
          ),
          AsyncValue(hasError: true) => DesignLabel(
            sheet.tr('projects.wizard.people_failed'),
          ),
          _ => const LinearProgressIndicator(),
        },
      ),
    );
    if (picked != null) onPick(picked);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final name = personName(ref, value);
    return TmsPickerBox(
      icon: TmsIcons.person,
      text: name.isEmpty ? '…' : name,
      onTap: () => _open(context, ref),
    );
  }
}

Future<DateTime?> _date(BuildContext context, DateTime? initial) {
  final now = DateTime.now();
  return showDatePicker(
    context: context,
    initialDate: initial ?? now,
    firstDate: DateTime(now.year - 1),
    lastDate: DateTime(now.year + 5),
  );
}

String wizardDay(BuildContext context, DateTime d) =>
    DateFormat.yMMMd(context.locale.toString()).format(d);

/// Step 1: what the project is, who owns it and who accepts it.
class OutcomeStep extends ConsumerWidget {
  const OutcomeStep({super.key, required this.noun});
  final String noun;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final draft = ref.watch(newProjectProvider);
    final n = ref.read(newProjectProvider.notifier);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: DesignSpace.section,
      children: [
        TmsTextField(
          label: context.tr('projects.wizard.name_$noun'),
          hint: context.tr('projects.wizard.name_ph'),
          initialValue: draft.name,
          autofocus: draft.name.isEmpty,
          onChanged: n.setName,
        ),
        TmsTextField(
          label: context.tr('projects.wizard.outcome'),
          hint: context.tr('projects.wizard.outcome_ph'),
          initialValue: draft.outcome,
          minLines: 3,
          maxLines: 5,
          onChanged: n.setOutcome,
        ),
        TmsFormSection(
          label: context.tr('projects.wizard.owner'),
          child: PersonPicker(value: draft.owner, onPick: n.setOwner),
        ),
        TmsFormSection(
          label: context.tr('projects.wizard.accept'),
          child: PersonPicker(value: draft.accept, onPick: n.setAccept),
        ),
        TmsFormSection(
          label: context.tr('projects.wizard.due'),
          child: Row(
            spacing: 8,
            children: [
              Expanded(
                child: TmsPickerBox(
                  icon: TmsIcons.calendar,
                  text: draft.due == null
                      ? context.tr('projects.wizard.pick_date')
                      : wizardDay(context, draft.due!),
                  onTap: () async {
                    final d = await _date(context, draft.due);
                    if (d != null) n.setDue(d);
                  },
                ),
              ),
              if (draft.due != null)
                IconButton(
                  tooltip: context.tr('projects.wizard.clear_date'),
                  onPressed: () => n.setDue(null),
                  icon: Icon(TmsIcons.close, color: context.muted),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Step 2: a built-in template or a blank project.
class TemplateStep extends ConsumerWidget {
  const TemplateStep({super.key, required this.kind});
  final WorkspaceKind kind;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final picked = ref.watch(newProjectProvider.select((d) => d.base?.key));
    final n = ref.read(newProjectProvider.notifier);
    final templates = templatesFor(kind);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: DesignSpace.item,
      children: [
        DesignLabel(context.tr('projects.wizard.pick_hint')),
        TemplateCard(
          template: blankTemplate,
          tone: 0,
          selected: picked == blankTemplate.key,
          onTap: () => n.pick(blankTemplate),
        ),
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text(
            context.tr('projects.wizard.built_in').toUpperCase(),
            style: TextStyle(
              color: context.muted,
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              letterSpacing: 1,
            ),
          ),
        ),
        for (final (i, t) in templates.indexed)
          TemplateCard(
            template: t,
            tone: i + 1,
            selected: picked == t.key,
            onTap: () => n.pick(t),
          ),
      ],
    );
  }
}

/// Step 4: when it starts and who plays each role.
class PeopleStep extends ConsumerWidget {
  const PeopleStep({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final draft = ref.watch(newProjectProvider);
    final n = ref.read(newProjectProvider.notifier);
    final roles = draft.template?.roles ?? const <String>[];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: DesignSpace.section,
      children: [
        TmsFormSection(
          label: context.tr('projects.wizard.start'),
          child: TmsPickerBox(
            icon: TmsIcons.calendar,
            text: wizardDay(context, draft.start),
            onTap: () async {
              final d = await _date(context, draft.start);
              if (d != null) n.setStart(d);
            },
          ),
        ),
        TmsFormSection(
          label: context.tr('projects.wizard.roles'),
          helper: context.tr('projects.wizard.invites'),
          child: roles.isEmpty
              ? DesignLabel(context.tr('projects.wizard.no_roles'))
              : DesignCard(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    spacing: 12,
                    children: [
                      for (final role in roles)
                        Row(
                          spacing: 12,
                          children: [
                            SizedBox(
                              width: 110,
                              child: Text(
                                role,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            Expanded(
                              child: PersonPicker(
                                value: draft.roles[role] ?? draft.owner,
                                onPick: (p) => n.setRole(role, p),
                              ),
                            ),
                          ],
                        ),
                    ],
                  ),
                ),
        ),
      ],
    );
  }
}
