import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../router/tms_routes.dart';
import '../../../../shared/design/design_tokens.dart';
import '../../../../shared/design/design_widgets.dart';
import '../../../../shared/design/tms_icons.dart';
import '../../../../shared/kit/kit.dart';
import '../../../attendance/application/attendance_settings_controller.dart';
import '../../../workspace/domain/workspace_kind.dart';
import '../../application/admin_controller.dart';
import '../../application/onboarding_controller.dart';
import 'add_users_forms.dart';

/// Every other workspace setting, as on the web's settings tabs: people
/// and joining, attendance, visitor desks, guest check-in, routines, the
/// organogram and approval types.
class SettingsHub extends ConsumerWidget {
  const SettingsHub({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final kind = ref.watch(adminKindProvider);
    final manage = ref.watch(canManageWorkspaceProvider);
    final business = kind == WorkspaceKind.business;
    final team = kind != WorkspaceKind.individual;
    return DesignSection(
      children: [
        if (team)
          DesignTile(
            icon: TmsIcons.groups,
            title: context.tr('admin.titles.${kind.name}'),
            onTap: () => TmsRoute.members.open(context),
          ),
        if (team && manage)
          DesignTile(
            icon: TmsIcons.link,
            color: DesignColor.blue,
            title: context.tr('admin.hub.joining'),
            subtitle: context.tr('admin.hub.joining_body'),
            onTap: () => designSheet<void>(
              context,
              title: context.tr('admin.hub.joining'),
              builder: (_) => const _Joining(),
            ),
          ),
        if (business && manage)
          DesignTile(
            icon: TmsIcons.clock,
            color: DesignColor.green,
            title: context.tr('common.attendance'),
            subtitle: context.tr('admin.hub.attendance_body'),
            onTap: () {
              ref.read(attendanceStartTabProvider.notifier).settings();
              TmsRoute.attendance.open(context);
            },
          ),
        DesignTile(
          icon: TmsIcons.badge,
          color: DesignColor.rose,
          title: context.tr('visitors.setup.title'),
          subtitle: context.tr('admin.hub.desks_body'),
          onTap: () => TmsRoute.visitorSetup.open(context),
        ),
        DesignTile(
          icon: TmsIcons.qrCode,
          color: DesignColor.teal,
          title: context.tr('visitors.checkin.title'),
          subtitle: context.tr('admin.hub.guests_body'),
          onTap: () => TmsRoute.selfCheckin.open(context),
        ),
        DesignTile(
          icon: TmsIcons.report,
          color: DesignColor.green,
          title: context.tr('admin.routines.title'),
          onTap: () => TmsRoute.routines.open(context),
        ),
        if (business)
          DesignTile(
            icon: TmsIcons.board,
            color: DesignColor.teal,
            title: context.tr('admin.org.title'),
            onTap: () => TmsRoute.organogram.open(context),
          ),
        if (business)
          DesignTile(
            icon: TmsIcons.shieldTick,
            color: DesignColor.amber,
            title: context.tr('admin.approvals.title'),
            onTap: () => TmsRoute.approvalTypes.open(context),
          ),
      ],
    );
  }
}

/// The signup link, and a way to the requests waiting for approval.
class _Joining extends ConsumerWidget {
  const _Joining();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final waiting = ref.watch(joinRequestsProvider).value?.length ?? 0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: DesignSpace.field,
      children: [
        const SignupLinkForm(),
        DesignSection(
          children: [
            DesignTile(
              icon: TmsIcons.personAdd,
              title: context.tr('admin.hub.requests'),
              subtitle: waiting == 0
                  ? context.tr('admin.hub.no_requests')
                  : context.plural('admin.hub.waiting', waiting),
              trailing: waiting == 0 ? null : KitCount(waiting),
              onTap: () {
                Navigator.pop(context);
                TmsRoute.members.open(context);
              },
            ),
          ],
        ),
      ],
    );
  }
}
