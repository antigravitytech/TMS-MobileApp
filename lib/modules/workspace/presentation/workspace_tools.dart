import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../router/tms_routes.dart';
import '../../../shared/design/design_tokens.dart';
import '../../../shared/design/design_widgets.dart';
import '../../../shared/design/tms_icons.dart';
import '../../admin/application/admin_controller.dart';
import '../../tasks/application/tasks_controller.dart';
import '../../tasks/domain/task.dart';
import '../application/local_workspaces.dart';
import '../domain/workspace_kind.dart';
import 'widgets/workspace_ui.dart';

part 'widgets/workspace_tool_groups.dart';

typedef _Tool = (String, IconData, Color, Object);

class WorkspaceTools extends ConsumerWidget {
  const WorkspaceTools({super.key, required this.kind, this.live = false});
  final WorkspaceKind kind;
  final bool live;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final groups = [
      for (final (heading, items) in switch (kind) {
        WorkspaceKind.business => _business,
        WorkspaceKind.family => _family,
        WorkspaceKind.individual => _individual,
        _ => _special,
      })
        (
          heading,
          [
            ...items,
            // Work sent back to me, as the web sidebar's shortcut.
            if (heading == 'more.tools.work' || heading == 'more.tools.my_work')
              (
                'more.tools.returned',
                TmsIcons.undo,
                DesignColor.red,
                TaskStatus.returned,
              ),
          ],
        ),
      // Owners and admins run the workspace from here.
      if (ref.watch(canManageWorkspaceProvider)) ('admin.group', _admin(kind)),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (heading, items) in groups) ...[
          Padding(
            padding: const EdgeInsets.only(top: 14, bottom: 10),
            child: Text(
              context.tr(heading).toUpperCase(),
              style: TextStyle(
                color: context.muted,
                fontSize: 11,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.1,
              ),
            ),
          ),
          LayoutBuilder(
            builder: (context, bounds) => Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                for (final (label, icon, color, destination) in items.where(
                  (tool) =>
                      !(live &&
                          kind == WorkspaceKind.family &&
                          tool.$4 == TmsRoute.kidHome),
                ))
                  SizedBox(
                    width: (bounds.maxWidth - 20) / 3,
                    child: DesignCard(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 5,
                        vertical: 12,
                      ),
                      onTap: () async {
                        if (destination is WorkspaceKind) {
                          await saveWorkspaceChange(context, () async {
                            await ref
                                .read(localWorkspacesProvider.notifier)
                                .select(destination.name);
                            if (context.mounted) TmsRoute.home.reset(context);
                          });
                        } else if (destination is WorkspaceSection) {
                          destination.open(context);
                        } else if (live &&
                            kind == WorkspaceKind.family &&
                            destination == TmsRoute.visitors) {
                          WorkspaceSection.visitors.open(context);
                        } else if (destination is TaskStatus) {
                          ref
                              .read(taskStatusRequestProvider.notifier)
                              .show(destination);
                          TmsRoute.tasks.open(context);
                        } else if (destination is TmsRoute) {
                          destination.open(context);
                        }
                      },
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 78),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          spacing: 10,
                          children: [
                            Container(
                              width: 38,
                              height: 38,
                              decoration: BoxDecoration(
                                color: color.withValues(alpha: .16),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Icon(icon, color: color, size: 20),
                            ),
                            Text(
                              context.tr(label),
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

/// Owners' and admins' tools for running the workspace.
List<_Tool> _admin(WorkspaceKind kind) => [
  if (kind != WorkspaceKind.individual)
    (
      'admin.titles.${kind.name}',
      TmsIcons.people,
      DesignColor.purple,
      TmsRoute.members,
    ),
  (
    'admin.routines.manage',
    TmsIcons.report,
    DesignColor.green,
    TmsRoute.routines,
  ),
  if (kind == WorkspaceKind.business)
    ('admin.org.title', TmsIcons.board, DesignColor.teal, TmsRoute.organogram),
  if (kind == WorkspaceKind.business)
    (
      'admin.approvals.title',
      TmsIcons.shieldTick,
      DesignColor.amber,
      TmsRoute.approvalTypes,
    ),
  (
    'admin.settings.title',
    TmsIcons.settings,
    DesignColor.blue,
    TmsRoute.workspaceSettings,
  ),
];
