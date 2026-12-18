import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../router/tms_routes.dart';
import '../../../../shared/design/design_tokens.dart';
import '../../../../shared/design/design_widgets.dart';
import '../../../../shared/design/tms_icons.dart';
import '../../../../shared/kit/kit.dart';
import '../../../chat/application/chat_session.dart';
import '../../../chat/data/chat_directory.dart';
import '../../../chat/data/chat_repository.dart';
import '../../../tasks/presentation/tasks_screen.dart' show taskErrorMessage;
import '../../application/teams_controller.dart';
import '../../domain/team.dart';
import '../../../../shared/widgets/tms_avatar.dart';

/// Opens a direct message with a team member.
Future<void> messageTeamMember(
  BuildContext context,
  WidgetRef ref,
  TeamMember member,
) async {
  try {
    final inbox = await ref.read(chatDirectoryProvider.future);
    final contact = ChatContact(
      kitPerson(member.name).$1,
      'a1',
      member.name,
      '',
      false,
      id: member.userId,
      photo: member.photo,
    );
    var row = await ref.read(chatRepositoryProvider).start(inbox, [
      contact,
    ], group: false);
    // Prototype people reopen their sample thread.
    if (row.id.isEmpty) {
      row = inbox.recent.where((r) => r.name == member.name).firstOrNull ?? row;
    }
    if (!context.mounted) return;
    ref.read(chatSessionProvider(inbox.workspace).notifier).open(row);
    TmsRoute.conversation.open(context);
  } catch (error) {
    if (context.mounted) designToast(context, taskErrorMessage(context, error));
  }
}

/// Members grouped by lane, as on the web team page, with each person's
/// workload and, for managers, a lane picker.
class TeamLanes extends ConsumerWidget {
  const TeamLanes({super.key, required this.team, required this.canManage});
  final TeamDetail team;
  final bool canManage;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final groups = [
      for (final lane in team.lanes)
        (
          name: lane.name,
          members: [
            for (final m in team.members)
              if (m.laneId == lane.id) m,
          ],
        ),
      (
        name: context.tr(
          team.lanes.isEmpty ? 'teams.detail.members' : 'teams.detail.other',
        ),
        members: [
          for (final m in team.members)
            if (!team.lanes.any((l) => l.id == m.laneId)) m,
        ],
      ),
    ].where((g) => g.members.isNotEmpty);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: DesignSpace.section,
      children: [
        for (final g in groups)
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 10,
            children: [
              Row(
                spacing: 6,
                children: [
                  Icon(TmsIcons.code, size: 15, color: context.lavender),
                  Text(
                    g.name.toUpperCase(),
                    style: TextStyle(
                      color: context.muted,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1,
                    ),
                  ),
                  Text(
                    '· ${g.members.length}',
                    style: TextStyle(color: context.muted, fontSize: 11.5),
                  ),
                ],
              ),
              for (final m in g.members)
                _MemberCard(
                  key: ValueKey(m.membershipId),
                  team: team,
                  member: m,
                  canManage: canManage,
                ),
            ],
          ),
      ],
    );
  }
}

class _MemberCard extends ConsumerWidget {
  const _MemberCard({
    super.key,
    required this.team,
    required this.member,
    required this.canManage,
  });
  final TeamDetail team;
  final TeamMember member;
  final bool canManage;

  Future<void> _lane(BuildContext context, WidgetRef ref) async {
    const none = '';
    final picked = await designSheet<String>(
      context,
      title: context.tr(
        'teams.detail.lane_for',
        namedArgs: {'name': member.name},
      ),
      builder: (sheet) => DesignSection(
        children: [
          for (final (id, name) in [
            (none, context.tr('teams.detail.no_lane')),
            for (final l in team.lanes) (l.id, l.name),
          ])
            DesignTile(
              title: name,
              trailing: (member.laneId ?? none) == id
                  ? const Icon(TmsIcons.check, color: DesignColor.purple)
                  : null,
              onTap: () => Navigator.pop(sheet, id),
            ),
        ],
      ),
    );
    if (picked == null || !context.mounted) return;
    try {
      await ref
          .read(teamDetailProvider(team.id).notifier)
          .setLane(member, picked == none ? null : picked);
    } catch (error) {
      if (context.mounted) {
        designToast(context, taskErrorMessage(context, error));
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final m = member;
    final load = m.open >= 3
        ? DesignColor.red
        : m.open == 2
        ? DesignColor.amber
        : DesignColor.green;
    final lane = team.lanes.where((l) => l.id == m.laneId).firstOrNull;
    return DesignCard(
      padding: const EdgeInsets.fromLTRB(14, 12, 6, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 10,
        children: [
          Row(
            spacing: 12,
            children: [
              Container(
                padding: const EdgeInsets.all(2),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: m.lead ? DesignColor.purple : DesignColor.teal,
                    width: 1.5,
                  ),
                ),
                child: TmsAvatar(name: m.name, photo: m.photo, size: 38),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 2,
                  children: [
                    Row(
                      spacing: 6,
                      children: [
                        Flexible(
                          child: Text(
                            m.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        if (m.lead)
                          Text(
                            context.tr('teams.detail.lead'),
                            style: TextStyle(
                              color: context.lavender,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                      ],
                    ),
                    if (m.title.isNotEmpty)
                      Text(
                        m.title,
                        style: TextStyle(color: context.muted, fontSize: 12.5),
                      ),
                  ],
                ),
              ),
              IconButton(
                tooltip: context.tr(
                  'teams.detail.message',
                  namedArgs: {'name': m.name},
                ),
                onPressed: () => messageTeamMember(context, ref, m),
                icon: Icon(TmsIcons.chat, size: 20, color: context.muted),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 6,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        context.tr('teams.detail.workload'),
                        style: TextStyle(color: context.muted, fontSize: 12),
                      ),
                    ),
                    Text(
                      context.tr(
                        'teams.detail.in_progress',
                        namedArgs: {'count': '${m.open}'},
                      ),
                      style: TextStyle(
                        color: load,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
                ClipRRect(
                  borderRadius: BorderRadius.circular(3),
                  child: LinearProgressIndicator(
                    value: (m.open * 30).clamp(6, 100) / 100,
                    minHeight: 5,
                    backgroundColor: context.raised,
                    color: load,
                  ),
                ),
                if (canManage && team.lanes.isNotEmpty)
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: OutlinedButton.icon(
                      onPressed: () => _lane(context, ref),
                      iconAlignment: IconAlignment.end,
                      icon: const Icon(TmsIcons.chevronDown, size: 16),
                      label: Text(
                        lane?.name ?? context.tr('teams.detail.no_lane'),
                      ),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: context.foreground,
                        side: BorderSide(color: context.outline),
                        minimumSize: const Size(0, 36),
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
