import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import '../../../../router/tms_routes.dart';
import '../../../admin/presentation/widgets/invite_sheet.dart';
import '../../../../shared/design/quick_dial.dart';
import '../../domain/workspace_kind.dart';
import 'workspace_quick_add_actions.dart';
import 'workspace_ui.dart';

class WorkspaceQuickAdd extends StatelessWidget {
  const WorkspaceQuickAdd({
    super.key,
    required this.kind,
    this.onSection,
    this.sections,
  });
  final WorkspaceKind kind;
  final Set<WorkspaceSection>? sections;
  final ValueChanged<WorkspaceSection>? onSection;

  void _open(BuildContext context, WorkspaceSection section) {
    if (onSection case final open?) {
      open(section);
    } else if (kind == WorkspaceKind.family &&
        section == WorkspaceSection.chores) {
      TmsRoute.familyTask.open(context);
    } else if (const {
          WorkspaceKind.alumni,
          WorkspaceKind.church,
          WorkspaceKind.estate,
          WorkspaceKind.committee,
          WorkspaceKind.club,
        }.contains(kind) &&
        section == WorkspaceSection.tasks) {
      // "New task" and "New assignment" open the shared task composer, as
      // in the prototype.
      TmsRoute.newTask.open(context);
    } else if (kind == WorkspaceKind.alumni &&
        section == WorkspaceSection.directory) {
      // "Add classmate" invites them to the workspace.
      showInviteSheet(context);
    } else {
      section.open(context);
    }
  }

  @override
  Widget build(BuildContext context) => QuickDialFab<WorkspaceSection>(
    tooltip: context.tr('workspace_quick_add.label'),
    closeLabel: context.tr('common.back'),
    eyebrow: context.tr('workspace_quick_add.label'),
    title: context.tr(quickAddHeading(kind)),
    items: (context) => [
      for (final (key, icon, color, section) in quickAddActions(kind))
        if (sections?.contains(section) ?? true)
          QuickDialItem(
            label: context.tr(key),
            icon: icon,
            color: color,
            value: section,
          ),
    ],
    onSelected: (section) => _open(context, section),
  );
}
