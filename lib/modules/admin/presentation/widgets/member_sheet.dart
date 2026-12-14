import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/design/design_tokens.dart';
import '../../../../shared/design/design_widgets.dart';
import '../../../../shared/design/tms_icons.dart';
import '../../../../shared/kit/kit.dart';
import '../../../../shared/widgets/tms_confirm_dialog.dart';
import '../../../tasks/presentation/tasks_screen.dart' show taskErrorMessage;
import '../../application/admin_controller.dart';
import '../../domain/admin.dart';
import 'admin_ui.dart';
import 'member_edit_sheet.dart';

Future<void> showMemberSheet(BuildContext context, WorkspaceMember member) =>
    designSheet<void>(
      context,
      title: '',
      builder: (_) => _MemberDetails(id: member.id),
    );

class _MemberDetails extends ConsumerStatefulWidget {
  const _MemberDetails({required this.id});
  final String id;
  @override
  ConsumerState<_MemberDetails> createState() => _MemberDetailsState();
}

class _MemberDetailsState extends ConsumerState<_MemberDetails> {
  var _busy = false;

  MembersController get _members => ref.read(membersProvider.notifier);

  Future<void> _run(Future<void> Function() action, String toast) async {
    setState(() => _busy = true);
    try {
      await action();
      if (mounted) designToast(context, toast);
    } catch (error) {
      if (mounted) designToast(context, taskErrorMessage(context, error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<bool> _confirm(String title, String body, String label) =>
      showTmsConfirmDialog(
        context,
        title: title,
        message: body,
        confirmLabel: label,
        icon: TmsIcons.warning,
        destructive: true,
      );

  @override
  Widget build(BuildContext context) {
    final m = ref
        .watch(membersProvider)
        .value
        ?.where((m) => m.id == widget.id)
        .firstOrNull;
    if (m == null) return const AdminLoading();
    final myRole = ref.watch(workspaceRoleProvider).value;
    final manage = myRole == MemberRole.owner || myRole == MemberRole.admin;
    final locked = m.me
        ? 'admin.members.cant_change_own'
        : m.creator
        ? 'admin.members.workspace_owner'
        : m.role == MemberRole.owner && myRole != MemberRole.owner
        ? 'admin.members.owner_only'
        : null;
    final editable = manage && locked == null && !_busy;
    // Admins can fix their own profile too, as on the web.
    final editProfile =
        manage && !m.invite && (locked == null || m.me) && !_busy;
    final named = {'name': m.name};
    final face = kitPerson(m.name);
    final facts = [
      if (m.jobTitle.isNotEmpty)
        (TmsIcons.work, context.tr('admin.members.job_title'), m.jobTitle),
      if (m.team.isNotEmpty)
        (TmsIcons.groups, context.tr('admin.members.team'), m.team),
      if (m.phone.isNotEmpty)
        (TmsIcons.phone, context.tr('admin.edit.phone'), m.phone),
      if (m.location.isNotEmpty)
        (TmsIcons.location, context.tr('admin.edit.location'), m.location),
      if (m.unmapped)
        (
          TmsIcons.warning,
          context.tr('common.line_manager'),
          context.tr('admin.edit.no_manager'),
        )
      else if (m.reportsTo.isNotEmpty)
        (
          TmsIcons.person,
          context.tr('common.line_manager'),
          context.tr(
            'admin.members.reports_to',
            namedArgs: {'name': m.reportsTo},
          ),
        ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 16,
      children: [
        Row(
          spacing: 14,
          children: [
            DesignAvatar(face.$1, color: face.$2, size: 56),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 4,
                children: [
                  Text(
                    m.name,
                    style: const TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  DesignLabel(m.email),
                  Row(
                    spacing: 8,
                    children: [
                      MemberRoleTag(role: m.role),
                      MemberStatusLabel(status: m.status),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
        if (facts.isNotEmpty)
          DesignSection(
            children: [
              for (final (icon, label, value) in facts)
                DesignTile(icon: icon, title: value, subtitle: label),
            ],
          ),
        if (editProfile)
          DesignButton(
            context.tr('admin.edit.title'),
            icon: TmsIcons.edit,
            secondary: true,
            onPressed: () => showMemberEditSheet(context, m),
          ),
        if (m.invite) ...[
          DesignLabel(context.tr('admin.members.invite_pending')),
          if (manage) ...[
            DesignButton(
              context.tr('admin.members.resend'),
              icon: TmsIcons.send,
              busy: _busy,
              onPressed: () => _run(
                () => _members.resend(m),
                context.tr(
                  'admin.members.resent_to',
                  namedArgs: {'email': m.email},
                ),
              ),
            ),
            if (ref.watch(inviteLinkProvider) case final link?)
              DesignButton(
                context.tr('admin.members.copy_link'),
                icon: TmsIcons.link,
                secondary: true,
                busy: _busy,
                onPressed: () => _run(() async {
                  final url = await link(m);
                  await Clipboard.setData(ClipboardData(text: url));
                }, context.tr('admin.members.link_copied')),
              ),
            TextButton.icon(
              onPressed: _busy
                  ? null
                  : () async {
                      if (!await _confirm(
                        context.tr('admin.members.cancel_invite'),
                        context.tr('admin.members.cancel_invite_body'),
                        context.tr('admin.members.cancel_invite'),
                      )) {
                        return;
                      }
                      if (!context.mounted) return;
                      final toast = context.tr('admin.members.cancelled');
                      final navigator = Navigator.of(context);
                      await _run(() => _members.remove(m), toast);
                      navigator.maybePop();
                    },
              style: TextButton.styleFrom(foregroundColor: DesignColor.red),
              icon: const Icon(TmsIcons.close, size: 18),
              label: Text(context.tr('admin.members.cancel_invite')),
            ),
          ],
        ] else ...[
          if (m.role != MemberRole.owner)
            DesignSection(
              children: [
                AdminSwitch(
                  title: context.tr('admin.members.admin_access'),
                  subtitle: context.tr('admin.members.admin_access_body'),
                  value: m.role == MemberRole.admin,
                  onChanged: editable
                      ? (on) => _run(
                          () => _members.setRole(
                            m,
                            on ? MemberRole.admin : MemberRole.member,
                          ),
                          context.tr(
                            on
                                ? 'admin.members.now_admin'
                                : 'admin.members.admin_removed',
                            namedArgs: named,
                          ),
                        )
                      : null,
                ),
              ],
            ),
          if (locked != null && manage) DesignLabel(context.tr(locked)),
          if (editable && m.status == MemberStatus.active)
            DesignButton(
              context.tr('admin.members.deactivate'),
              icon: TmsIcons.removeCircle,
              secondary: true,
              onPressed: () async {
                if (!await _confirm(
                  context.tr(
                    'admin.members.deactivate_title',
                    namedArgs: named,
                  ),
                  context.tr('admin.members.deactivate_body'),
                  context.tr('admin.members.deactivate'),
                )) {
                  return;
                }
                if (!context.mounted) return;
                await _run(
                  () => _members.setActive(m, false),
                  context.tr('admin.members.deactivated', namedArgs: named),
                );
              },
            ),
          if (editable && m.status == MemberStatus.suspended)
            DesignButton(
              context.tr('admin.members.reactivate'),
              icon: TmsIcons.checkCircle,
              onPressed: () => _run(
                () => _members.setActive(m, true),
                context.tr('admin.members.reactivated', namedArgs: named),
              ),
            ),
          if (editable)
            TextButton.icon(
              onPressed: () async {
                if (!await _confirm(
                  context.tr('admin.members.remove_title', namedArgs: named),
                  context.tr('admin.members.remove_body'),
                  context.tr('admin.members.remove'),
                )) {
                  return;
                }
                if (!context.mounted) return;
                final toast = context.tr(
                  'admin.members.removed',
                  namedArgs: named,
                );
                final navigator = Navigator.of(context);
                await _run(() => _members.remove(m), toast);
                navigator.maybePop();
              },
              style: TextButton.styleFrom(foregroundColor: DesignColor.red),
              icon: const Icon(TmsIcons.delete, size: 18),
              label: Text(context.tr('admin.members.remove')),
            ),
        ],
      ],
    );
  }
}
