import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/network/api_response.dart';
import '../../../../shared/design/design_tokens.dart';
import '../../../../shared/design/design_widgets.dart';
import '../../../../shared/design/tms_icons.dart';
import '../../../../shared/widgets/tms_confirm_dialog.dart';
import '../../../authentication/domain/account.dart';
import '../../../tasks/presentation/tasks_screen.dart' show taskErrorMessage;
import '../../application/project_detail_controller.dart';
import '../../application/project_members_controller.dart';
import '../../domain/project_members.dart';
import 'project_member_sheet.dart';

/// Who is on the project, their roles and task numbers, with adding and
/// removing for the PM, alternate PM and workspace admins.
class ProjectMembersCard extends ConsumerWidget {
  const ProjectMembersCard({
    super.key,
    required this.projectId,
    required this.canManage,
  });
  final String projectId;
  final bool canManage;

  Future<void> _remove(
    BuildContext context,
    WidgetRef ref,
    ProjectMember member,
  ) async {
    final name = {'name': member.name};
    final confirmed = await showTmsConfirmDialog(
      context,
      title: context.tr('project.members.remove_title', namedArgs: name),
      message: context.tr('project.members.remove_body'),
      confirmLabel: context.tr('project.members.remove'),
      icon: TmsIcons.removePerson,
      destructive: true,
    );
    if (!confirmed || !context.mounted) return;
    try {
      await ref.read(projectMembersProvider(projectId).notifier).remove(member);
      if (context.mounted) {
        designToast(
          context,
          context.tr('project.members.removed', namedArgs: name),
        );
      }
    } catch (error) {
      if (!context.mounted) return;
      designToast(
        context,
        error is AccountFailure && error.type == NetworkFailureType.conflict
            ? context.tr('project.members.has_open_tasks', namedArgs: name)
            : taskErrorMessage(context, error),
      );
    }
  }

  /// Their role choices for the plan's mode, and Remove when allowed.
  Future<void> _manage(
    BuildContext context,
    WidgetRef ref,
    ProjectMember member,
  ) async {
    final mode =
        ref.read(projectDetailProvider(projectId)).value?.mode ?? 'Simple';
    final choice = await designSheet<String>(
      context,
      title: member.name,
      builder: (sheet) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: [
          DesignLabel(context.tr('project.members.change_role')),
          DesignSection(
            children: [
              for (final role in projectRolesFor(mode, member.projectRole))
                DesignTile(
                  title: context.tr('project.members.roles.$role.name'),
                  subtitle: context.tr('project.members.roles.$role.hint'),
                  trailing: role == member.projectRole
                      ? const Icon(TmsIcons.check, color: DesignColor.purple)
                      : null,
                  onTap: () => Navigator.pop(sheet, role),
                ),
            ],
          ),
          if (member.removable)
            DesignSection(
              children: [
                DesignTile(
                  icon: TmsIcons.removePerson,
                  color: DesignColor.red,
                  title: context.tr(
                    'project.members.remove_name',
                    namedArgs: {'name': member.name},
                  ),
                  onTap: () => Navigator.pop(sheet, ''),
                ),
              ],
            ),
        ],
      ),
    );
    if (choice == null || !context.mounted) return;
    if (choice.isEmpty) return _remove(context, ref, member);
    if (choice == member.projectRole) return;
    final role = context.tr('project.members.roles.$choice.name');
    try {
      await ref
          .read(projectMembersProvider(projectId).notifier)
          .setRole(member, choice);
      if (context.mounted) {
        designToast(
          context,
          context.tr(
            'project.members.role_changed',
            namedArgs: {'name': member.name, 'role': role},
          ),
        );
      }
    } catch (error) {
      if (!context.mounted) return;
      designToast(context, taskErrorMessage(context, error));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(projectMembersProvider(projectId));
    final team = async.value;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        Row(
          children: [
            Expanded(
              child: DesignTitle(
                team == null
                    ? context.tr('project.members.title')
                    : context.plural(
                        'project.members.count',
                        team.members.length,
                      ),
              ),
            ),
            if (canManage && team != null)
              TextButton.icon(
                onPressed: team.available.isEmpty
                    ? null
                    : () => showAddProjectMembers(context, projectId),
                icon: const Icon(TmsIcons.addPerson, size: 18),
                label: Text(context.tr('project.members.add')),
                style: TextButton.styleFrom(
                  foregroundColor: context.lavender,
                  textStyle: Theme.of(
                    context,
                  ).textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w700),
                ),
              ),
          ],
        ),
        if (team == null && async.hasError) ...[
          DesignLabel(taskErrorMessage(context, async.error)),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: DesignButton(
              context.tr('workspaces.try_again'),
              secondary: true,
              onPressed: () =>
                  ref.invalidate(projectMembersProvider(projectId)),
            ),
          ),
        ] else if (team == null)
          const LinearProgressIndicator()
        else
          DesignSection(
            children: [
              for (final m in team.members)
                _MemberRow(
                  key: ValueKey(m.id),
                  member: m,
                  onManage: canManage && m.roleChangeable
                      ? () => _manage(context, ref, m)
                      : null,
                ),
            ],
          ),
        if (team != null && canManage && team.available.isEmpty)
          DesignLabel(context.tr('project.members.everyone_added')),
      ],
    );
  }
}

class _MemberRow extends StatelessWidget {
  const _MemberRow({super.key, required this.member, this.onManage});
  final ProjectMember member;
  final VoidCallback? onManage;

  @override
  Widget build(BuildContext context) {
    final m = member;
    final (roleLabel, roleColor) = switch (m.role) {
      ProjectMemberRole.pm => (
        context.tr('project.members.role.pm'),
        DesignColor.purple,
      ),
      ProjectMemberRole.alternate => (
        context.tr('project.members.role.alternate'),
        DesignColor.teal,
      ),
      ProjectMemberRole.member => (
        context.tr('project.members.roles.${m.projectRole}.name'),
        m.projectRole == 'project_manager' ? DesignColor.purple : context.muted,
      ),
    };
    final number = NumberFormat.decimalPattern(context.locale.toString());
    final stats = context.tr(
      'project.members.stats',
      namedArgs: {
        'assigned': number.format(m.assigned),
        'done': number.format(m.completed),
        'on_time': NumberFormat.percentPattern(
          context.locale.toString(),
        ).format(m.onTime / 100),
      },
    );
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(14, 12, 6, 12),
      child: Row(
        spacing: 12,
        children: [
          DesignAvatar(m.initials, size: 40, color: const Color(0xffc4bdf6)),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 3,
              children: [
                Row(
                  spacing: 8,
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
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: roleColor.withValues(alpha: .15),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        roleLabel,
                        style: TextStyle(
                          color: roleColor,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
                if (m.detail.isNotEmpty)
                  Text(
                    m.detail,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: context.muted, fontSize: 12.5),
                  ),
                Text(
                  stats,
                  style: TextStyle(color: context.muted, fontSize: 12),
                ),
              ],
            ),
          ),
          if (onManage != null)
            IconButton(
              onPressed: onManage,
              tooltip: context.tr(
                'project.members.manage_name',
                namedArgs: {'name': m.name},
              ),
              icon: Icon(TmsIcons.more, size: 20, color: context.muted),
            )
          else
            const SizedBox(width: 8),
        ],
      ),
    );
  }
}
