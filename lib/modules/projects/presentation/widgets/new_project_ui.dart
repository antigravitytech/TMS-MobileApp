/// What the New project wizard's steps share.
library;

import '../../application/new_project_controller.dart';
import '../../domain/project_templates.dart';
import '../../domain/work_plan.dart';
import 'new_project_template_card.dart' show templateText;
import 'project_ui.dart';

export '../../application/new_project_controller.dart';
export '../../application/new_project_people.dart';
export '../../domain/project_templates.dart';
export '../../domain/work_plan.dart';
export 'project_ui.dart';

/// [t] with its catalog name and purpose, so the plan made from it carries
/// them.
ProjectTemplate namedTemplate(BuildContext context, ProjectTemplate t) {
  if (t.custom || t.blank) return t;
  final (:name, :purpose) = templateText(context, t);
  return t.copyWith(name: name, purpose: purpose);
}

String templateIssueText(BuildContext context, TemplateIssue issue) =>
    context.tr('project.te.${issue.key}', namedArgs: issue.args);

/// The level of detail, changed from wherever you are.
class LevelSwitch extends ConsumerWidget {
  const LevelSwitch({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => KitSegment<String>(
    values: planModes,
    selected: ref.watch(newProjectProvider.select((s) => s.draft.mode)),
    label: (mode) => modeName(context, mode),
    onChanged: (mode) => ref
        .read(newProjectProvider.notifier)
        .change((d) => d.copyWith(mode: mode)),
  );
}
