import '../../application/project_members_controller.dart';
import '../../application/project_templates_controller.dart';
import 'project_edit_sheet.dart';
import 'project_form.dart';
import 'project_tabs.dart';
import 'project_ui.dart';

enum _Do { edit, mode, automations, report, template, close, delete }

/// The project's actions. [onDeleted] leaves the page once it's gone.
Future<void> showProjectMenu(
  BuildContext context,
  WidgetRef ref,
  ProjectDetail p, {
  required VoidCallback onMode,
  required ValueChanged<ProjectTab> onTab,
  required VoidCallback onDeleted,
}) async {
  final manage = p.can.manage;
  final action = await designSheet<_Do>(
    context,
    title: context.tr('project.actions'),
    builder: (sheet) => DesignSection(
      children: [
        for (final (what, icon, label) in [
          if (manage) (_Do.edit, TmsIcons.edit, 'project.edit.title'),
          if (manage) (_Do.mode, TmsIcons.settings, 'project.change_mode'),
          (_Do.automations, TmsIcons.power, 'project.tab.automations'),
          (_Do.report, TmsIcons.report, 'project.weekly_report'),
          (_Do.template, TmsIcons.copy, 'project.te.from_project'),
          if (manage)
            (
              _Do.close,
              p.plan.closed ? TmsIcons.undo : TmsIcons.flag,
              p.plan.closed
                  ? 'project.reopen_project'
                  : 'project.close_project',
            ),
          if (manage) (_Do.delete, TmsIcons.delete, 'project.delete.action'),
        ])
          DesignTile(
            title: sheet.tr(label),
            icon: icon,
            color: what == _Do.delete ? DesignColor.red : null,
            onTap: () => Navigator.pop(sheet, what),
          ),
      ],
    ),
  );
  if (action == null || !context.mounted) return;
  switch (action) {
    case _Do.edit:
      await showEditProject(context, p);
    case _Do.mode:
      onMode();
    case _Do.automations:
      onTab(ProjectTab.automations);
    case _Do.report:
      onTab(reportTab(p.plan.mode));
    case _Do.close:
      onTab(ProjectTab.close);
    case _Do.template:
      await _saveTemplate(context, ref, p);
    case _Do.delete:
      await _delete(context, ref, p, onDeleted);
  }
}

Future<void> _saveTemplate(
  BuildContext context,
  WidgetRef ref,
  ProjectDetail p,
) async {
  var name = p.name;
  final saved = await showProjectForm(
    context,
    title: context.tr('project.te.from_project'),
    hint: context.tr('project.te.from_project_hint'),
    fields: [
      FormFieldSpec.text(
        'name',
        context.tr('project.te.name'),
        required: true,
        initial: p.name,
      ),
    ],
    button: context.tr('project.save'),
    save: (v) async {
      name = v.text('name');
      await ref.read(projectTemplatesProvider.notifier).saveProject(p, name);
      return null;
    },
  );
  if (saved && context.mounted) {
    designToast(
      context,
      context.tr('project.te.saved', namedArgs: {'name': name}),
    );
  }
}

Future<void> _delete(
  BuildContext context,
  WidgetRef ref,
  ProjectDetail p,
  VoidCallback onDeleted,
) async {
  final sure = await showTmsConfirmDialog(
    context,
    title: context.tr('project.delete.title'),
    message: context.tr('project.delete.body', namedArgs: {'name': p.name}),
    confirmLabel: context.tr('project.delete.action'),
    icon: TmsIcons.delete,
    destructive: true,
  );
  if (!sure || !context.mounted) return;
  final deleted = await runProject(
    context,
    () => ref.read(deleteProjectProvider)(p.id),
    done: context.tr('project.delete.done'),
  );
  if (deleted) onDeleted();
}
