import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/services/media_service.dart';
import '../../../shared/design/design_widgets.dart';
import '../../../shared/design/tms_icons.dart';
import '../../../shared/kit/kit.dart';
import '../../../shared/kit/kit_controls.dart';
import '../../../shared/widgets/tms_chip.dart';
import '../../tasks/presentation/tasks_screen.dart' show taskErrorMessage;
import '../application/admin_controller.dart';
import '../domain/admin.dart';
import '../application/onboarding_controller.dart';
import 'widgets/admin_ui.dart';
import 'widgets/join_requests.dart';
import 'widgets/invite_sheet.dart';
import 'widgets/member_sheet.dart';

enum _Filter { all, active, requests, invited, admins, unmapped, deactivated }

bool _matches(_Filter f, WorkspaceMember m) => switch (f) {
  _Filter.all => true,
  _Filter.active => m.status == MemberStatus.active,
  _Filter.requests => false,
  _Filter.invited => m.status == MemberStatus.invited,
  _Filter.admins => m.manager && !m.invite,
  _Filter.unmapped => m.unmapped,
  _Filter.deactivated => m.status == MemberStatus.suspended,
};

/// People in the workspace, their roles, and pending invites.
class MembersScreen extends ConsumerStatefulWidget {
  const MembersScreen({super.key});
  @override
  ConsumerState<MembersScreen> createState() => _MembersScreenState();
}

class _MembersScreenState extends ConsumerState<MembersScreen> {
  final _search = TextEditingController();
  var _filter = _Filter.all;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  /// Saves the People CSV, as the web's Export.
  Future<void> _export() async {
    final export = ref.read(exportPeopleProvider);
    if (export == null) return;
    const name = 'people.csv';
    try {
      final saved = await MediaService.saveDocument(
        bytes: await export(),
        fileName: name,
        mimeType: 'text/csv',
      );
      if (saved != null && mounted) {
        designToast(
          context,
          context.tr('admin.members.exported', namedArgs: {'name': name}),
        );
      }
    } catch (error) {
      if (mounted) designToast(context, taskErrorMessage(context, error));
    }
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(membersProvider);
    final kind = ref.watch(adminKindProvider);
    final manage = ref.watch(canManageWorkspaceProvider);
    final members = async.value;
    final query = _search.text.trim().toLowerCase();
    final shown =
        [
          for (final m in members ?? const <WorkspaceMember>[])
            if (_matches(_filter, m) &&
                (query.isEmpty ||
                    m.name.toLowerCase().contains(query) ||
                    m.email.toLowerCase().contains(query)))
              m,
        ]..sort((a, b) {
          if (a.invite != b.invite) return a.invite ? 1 : -1;
          if (a.role != b.role) return a.role.index - b.role.index;
          return a.name.compareTo(b.name);
        });
    return DesignPage(
      title: context.tr('admin.titles.${kind.name}'),
      subtitle: members == null
          ? null
          : context.plural('admin.members.subtitle', members.length),
      subtitleBelow: true,
      actions: [
        if (manage &&
            members != null &&
            ref.watch(exportPeopleProvider) != null)
          DesignIcon(
            icon: TmsIcons.download,
            label: context.tr('admin.members.export'),
            onPressed: _export,
          ),
        if (manage && members != null)
          AdminAddButton(
            tooltip: context.tr('admin.members.add_user'),
            onPressed: () => showInviteSheet(context),
          ),
      ],
      children: [
        if (members == null && !async.hasError)
          const AdminLoading()
        else if (members == null)
          AdminError(
            message: taskErrorMessage(context, async.error),
            onRetry: () => ref.invalidate(membersProvider),
          )
        else ...[
          KitInput(
            controller: _search,
            hint: context.tr('admin.members.search'),
            onChanged: (_) => setState(() {}),
          ),
          TmsChipRow(
            padding: 0,
            children: [
              for (final f in _Filter.values)
                if (manage || (f != _Filter.requests && f != _Filter.unmapped))
                  TmsChip(
                    label: f == _Filter.requests
                        ? context.tr('admin.requests.filter')
                        : context.tr('admin.members.filters.${f.name}'),
                    selected: _filter == f,
                    count: f == _Filter.requests
                        ? ref.watch(joinRequestsProvider).value?.length ?? 0
                        : members.where((m) => _matches(f, m)).length,
                    onTap: () => setState(() => _filter = f),
                  ),
            ],
          ),
          if (_filter == _Filter.requests)
            const JoinRequests()
          else if (shown.isEmpty)
            DesignEmpty(
              context.tr('admin.members.no_users'),
              context.tr('admin.members.search'),
              icon: TmsIcons.searchEmpty,
            )
          else
            DesignSection(
              children: [
                for (final m in shown)
                  _MemberRow(
                    key: ValueKey(m.id),
                    member: m,
                    onTap: () => showMemberSheet(context, m),
                  ),
              ],
            ),
        ],
      ],
    );
  }
}

class _MemberRow extends StatelessWidget {
  const _MemberRow({super.key, required this.member, required this.onTap});
  final WorkspaceMember member;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final face = kitPerson(member.name);
    final faded = member.status != MemberStatus.active;
    return DesignTile(
      onTap: onTap,
      leading: Opacity(
        opacity: faded ? .55 : 1,
        child: DesignAvatar(face.$1, color: face.$2, size: 42),
      ),
      title: member.me
          ? '${member.name} · ${context.tr('admin.members.you')}'
          : member.name,
      subtitle: member.jobTitle.isNotEmpty ? member.jobTitle : member.email,
      trailing: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.end,
        spacing: 4,
        children: [
          MemberRoleTag(role: member.role),
          if (member.status != MemberStatus.active)
            MemberStatusLabel(status: member.status),
        ],
      ),
    );
  }
}
