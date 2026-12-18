import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/environment.dart';
import '../../../shared/design/design_tokens.dart';
import '../../../shared/design/design_widgets.dart';
import '../../../shared/design/tms_icons.dart';
import '../../../shared/widgets/tms_chip.dart';
import '../../admin/application/admin_controller.dart'
    show canManageWorkspaceProvider;
import '../../tasks/presentation/tasks_screen.dart' show taskErrorMessage;
import '../application/teams_controller.dart';
import '../domain/team.dart';
import 'widgets/team_admin_sheets.dart';
import 'widgets/team_lanes.dart';
import 'widgets/team_tabs.dart';
import 'widgets/team_ui.dart';

enum _Tab { tasks, routines, metrics, files }

/// One team, as on the web: who leads it, its people by lane with their
/// workload, and its tasks, routines, metrics and files.
class TeamDetailScreen extends ConsumerStatefulWidget {
  const TeamDetailScreen({super.key});
  @override
  ConsumerState<TeamDetailScreen> createState() => _TeamDetailScreenState();
}

class _TeamDetailScreenState extends ConsumerState<TeamDetailScreen> {
  var _tab = _Tab.tasks;

  @override
  Widget build(BuildContext context) {
    final opened = ref.watch(openedTeamProvider);
    if (opened == null) {
      return DesignPage(
        title: context.tr('teams.teams'),
        children: [
          DesignEmpty(
            context.tr('common.nothing_here'),
            context.tr('teams.empty'),
          ),
        ],
      );
    }
    final async = ref.watch(teamDetailProvider(opened.id));
    final team = async.value;
    final manage = ref.watch(teamCanManageProvider(opened.id));
    final workspaceManager = ref.watch(canManageWorkspaceProvider);
    return DesignPage(
      title: team?.name ?? opened.name,
      gap: DesignSpace.section,
      actions: [
        // Live teams only; the preview's teams keep their reference data.
        if (team != null && manage && ref.watch(environmentProvider).isLive)
          DesignIcon(
            icon: TmsIcons.more,
            label: context.tr('teams.admin.menu'),
            onPressed: () async {
              final deleted = await showTeamAdminMenu(
                context,
                ref,
                team,
                workspaceManager: workspaceManager,
              );
              if (deleted && context.mounted) Navigator.maybePop(context);
            },
          ),
      ],
      children: [
        if (team == null && async.hasError) ...[
          DesignLabel(taskErrorMessage(context, async.error)),
          DesignButton(
            context.tr('workspaces.try_again'),
            secondary: true,
            onPressed: () => ref.invalidate(teamDetailProvider(opened.id)),
          ),
        ] else if (team == null)
          const Padding(
            padding: EdgeInsets.all(40),
            child: Center(child: CircularProgressIndicator()),
          )
        else ...[
          _Hero(team: team),
          TeamLanes(team: team, canManage: manage),
          TmsChipRow(
            padding: 0,
            children: [
              for (final t in _Tab.values)
                TmsChip(
                  label: context.tr('teams.detail.tabs.${t.name}'),
                  selected: _tab == t,
                  onTap: () => setState(() => _tab = t),
                ),
            ],
          ),
          AnimatedSwitcher(
            duration: DesignMotion.duration(context, DesignMotion.fast),
            child: KeyedSubtree(
              key: ValueKey(_tab),
              child: switch (_tab) {
                _Tab.tasks => TeamTasksTab(teamId: team.id),
                _Tab.routines => TeamRoutinesTab(teamId: team.id),
                _Tab.metrics => TeamMetricsTab(stats: team.stats),
                _Tab.files => TeamFilesTab(teamId: team.id),
              },
            ),
          ),
        ],
      ],
    );
  }
}

class _Hero extends StatelessWidget {
  const _Hero({required this.team});
  final TeamDetail team;

  @override
  Widget build(BuildContext context) {
    final color = teamColor(team.color);
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: context.outline),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          stops: const [0, .55],
          colors: [
            Color.alphaBlend(color.withValues(alpha: .16), context.panel),
            context.panel,
          ],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 12,
        children: [
          Row(
            spacing: 14,
            children: [
              TeamIcon(color: color, size: 50),
              Expanded(
                child: Text(
                  context.plural(
                    'teams.lead_members',
                    team.members.length,
                    name: 'count',
                    namedArgs: {
                      'lead': team.leadName.isEmpty ? '—' : team.leadName,
                    },
                  ),
                  style: TextStyle(color: context.muted, fontSize: 13.5),
                ),
              ),
            ],
          ),
          if (team.description.isNotEmpty)
            Text(team.description, style: const TextStyle(height: 1.45)),
          AvatarStack(
            names: [for (final m in team.members) m.name],
            photos: [for (final m in team.members) m.photo],
          ),
        ],
      ),
    );
  }
}
