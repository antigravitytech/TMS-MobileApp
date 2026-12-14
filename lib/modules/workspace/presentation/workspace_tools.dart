import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../router/tms_routes.dart';
import '../../../shared/design/design_tokens.dart';
import '../../../shared/design/design_widgets.dart';
import '../../../shared/design/tms_icons.dart';
import '../../admin/application/admin_controller.dart';
import '../../tasks/application/tasks_controller.dart';
import '../../home/data/live_workspace_sections.dart';
import '../../tasks/domain/task.dart';
import '../application/local_workspaces.dart';
import '../domain/workspace_kind.dart';
import 'widgets/workspace_ui.dart';
import 'widgets/workspace_vocab.dart';

part 'widgets/workspace_tool_groups.dart';
part 'widgets/workspace_tool_alumni.dart';
part 'widgets/workspace_tool_church.dart';
part 'widgets/workspace_tool_club.dart';
part 'widgets/workspace_tool_committee.dart';
part 'widgets/workspace_tool_estate.dart';
part 'widgets/workspace_tool_event.dart';
part 'widgets/workspace_tool_individual.dart';

typedef _Tool = (String, IconData, Color, Object);

class WorkspaceTools extends ConsumerWidget {
  const WorkspaceTools({super.key, required this.kind, this.live = false});
  final WorkspaceKind kind;
  final bool live;
  Future<void> _open(
    BuildContext context,
    WidgetRef ref,
    Object destination,
  ) async {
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
      ref.read(taskStatusRequestProvider.notifier).show(destination);
      TmsRoute.tasks.open(context);
    } else if (destination is TmsRoute) {
      destination.open(context);
    }
  }

  /// Live workspaces can't switch local previews, and open only the
  /// sections the backend serves.
  bool _available(_Tool tool) => switch (tool.$4) {
    _ when !live => true,
    TmsRoute.kidHome => kind != WorkspaceKind.family,
    WorkspaceKind() => false,
    final WorkspaceSection s =>
      liveWorkspaceSections[kind]?.contains(s) ?? true,
    _ => true,
  };

  /// Specials name the shared pages in their own words, as their titles do.
  /// Performance keeps its name here, as in the web sidebar.
  String _label(BuildContext context, String key, Object destination) {
    if (!WorkspaceKind.specials.contains(kind)) return context.tr(key);
    final word = switch (destination) {
      TmsRoute.projects => WorkspaceWord.projects,
      TmsRoute.teams => WorkspaceWord.people,
      TmsRoute.attendance => WorkspaceWord.attendance,
      _ => null,
    };
    return word == null
        ? context.tr(key)
        : workspaceWord(context, kind, word, key);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final groups = [
      for (final (heading, items) in switch (kind) {
        WorkspaceKind.business => _business,
        WorkspaceKind.family => _family,
        WorkspaceKind.individual => _individual,
        WorkspaceKind.alumni => _alumni,
        WorkspaceKind.church => _church,
        WorkspaceKind.estate => _estate,
        WorkspaceKind.event => _event,
        WorkspaceKind.committee => _committee,
        WorkspaceKind.club => _club,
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
        for (final (heading, items) in groups)
          if (items.any(_available)) ...[
            Padding(
              padding: const EdgeInsets.only(top: 18, bottom: 10, left: 4),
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
            DesignSection(
              children: [
                for (final (label, icon, color, destination) in items.where(
                  _available,
                ))
                  DesignTile(
                    title: _label(context, label, destination),
                    icon: icon,
                    color: color,
                    onTap: () => _open(context, ref, destination),
                  ),
              ],
            ),
          ],
      ],
    );
  }
}

/// Owners' and admins' tools for running the workspace.
List<_Tool> _admin(WorkspaceKind kind) => [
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
