import 'package:easy_localization/easy_localization.dart';
import '../../../shared/widgets/tms_chip.dart';
import '../../authentication/presentation/widgets/sign_out.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../router/dashboard_tabs.dart';
import '../../../router/tms_routes.dart';
import '../../../shared/design/design_tokens.dart';
import '../../../shared/design/design_widgets.dart';
import '../application/local_workspaces.dart';
import '../application/workspace_preview.dart';
import '../../../shared/kit/kit.dart';
import 'workspace_tools.dart';
import '../domain/workspace_kind.dart';
import 'widgets/workspace_ui.dart';
import '../../../shared/design/tms_icons.dart';
import '../../../core/config/environment.dart';
import '../../../l10n/network_failure_localization.dart';
import '../../authentication/application/account_session.dart';
import '../../authentication/domain/account.dart';
import '../../authentication/presentation/account_screen.dart';
import '../../home/application/live_home.dart';
import '../../family/data/kid_home_data.dart';
import '../../home/data/live_space_projection.dart';
import '../../notifications/application/live_notifications.dart';
import '../../profile/application/profile_controller.dart';
import '../../profile/presentation/widgets/presence_labels.dart';

part 'widgets/more_live.dart';

class MoreScreen extends ConsumerWidget {
  const MoreScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) => DashboardTabRefresh(
    onReturn: () => _refreshMore(ref),
    child: _buildPage(context, ref),
  );

  Widget _buildPage(BuildContext context, WidgetRef ref) {
    // final state = ref.watch(workspacePreviewProvider);
    final live = ref.watch(environmentProvider).isLive;
    final active = live ? ref.watch(activeLiveWorkspaceProvider) : null;
    if (live && active == null) return const AccountScreen();
    final me = _moreHeader(ref, live);
    final workspace = live
        ? (active != null &&
                  (active.kind == 'individual' || active.kind == 'family')
              ? liveWorkspaceShell(active)
              : null)
        : ref.watch(localWorkspacesProvider).asData?.value.active;
    final head = workspace?.kind == WorkspaceKind.family
        ? workspace!
              .items(WorkspaceSection.household)
              .where((m) => m.fields['householdRole'] == 'head')
              .firstOrNull
        : null;
    final headFace = head == null ? null : kitPerson(head.title);
    final family = workspace?.kind == WorkspaceKind.family;
    final familyRole = live && family ? _moreFamilyRole(ref, active!) : null;
    final solo = workspace?.kind == WorkspaceKind.individual;
    final church = workspace?.kind == WorkspaceKind.church;
    final alumni = workspace?.kind == WorkspaceKind.alumni;
    final estate = workspace?.kind == WorkspaceKind.estate;
    final event = workspace?.kind == WorkspaceKind.event;
    final committee = workspace?.kind == WorkspaceKind.committee;
    final club = workspace?.kind == WorkspaceKind.club;
    // Family and Individual workspaces show the prototype's logo card.
    // final logoColor = family
    //     ? DesignColor.teal
    //     : solo
    //     ? KitColor.avatar(5)
    //     : church
    //     ? KitColor.avatar(1)
    //     : alumni
    //     ? KitColor.avatar(2)
    //     : estate
    //     ? KitColor.avatar(3)
    //     : event
    //     ? KitColor.avatar(4)
    //     : committee
    //     ? KitColor.avatar(7)
    //     : club
    //     ? KitColor.avatar(6)
    //     : null;
    Widget online(Widget avatar) => Stack(
      clipBehavior: Clip.none,
      children: [
        avatar,
        Positioned(
          right: 0,
          bottom: 0,
          child: Container(
            width: 14,
            height: 14,
            decoration: BoxDecoration(
              color: DesignColor.green,
              shape: BoxShape.circle,
              border: Border.all(color: context.panel, width: 2.5),
            ),
          ),
        ),
      ],
    );
    return DesignPage(
      title: context.tr('common.more'),
      tab: TmsRoute.more,
      navigation: workspace == null
          ? null
          : WorkspaceNavigation(kind: workspace.kind, active: TmsRoute.more),
      children: [
        DesignSection(
          children: [
            if (head != null)
              DesignTile(
                title: head.title,
                subtitle: context.tr('household.roles.head'),
                leading: online(
                  DesignAvatar(headFace!.$1, size: 52, color: headFace.$2),
                ),
                onTap: () => TmsRoute.household.open(context),
              )
            else if (solo ||
                church ||
                alumni ||
                estate ||
                event ||
                committee ||
                club)
              DesignTile(
                title: me.name,
                subtitle: [
                  me.job,
                  workspaceName(context, workspace!),
                ].where((value) => value.isNotEmpty).join(' · '),
                leading: online(
                  DesignAvatar(
                    kitPerson(me.name).$1,
                    size: 52,
                    color: KitColor.avatar(solo ? 5 : 2),
                  ),
                ),
                onTap: () => TmsRoute.profile.open(context),
              )
            else
              DesignTile(
                title: me.name,
                subtitle: [
                  me.job,
                  if (me.statusKey case final key?) context.tr(key),
                ].where((s) => s.isNotEmpty).join(' · '),
                leading: DesignAvatar(kitPerson(me.name).$1, size: 48),
                onTap: () => TmsRoute.profile.open(context),
              ),
          ],
        ),
        // DesignSection(
        //   children: [
        //     if (logoColor != null)
        //       _FamilyWorkspaceTile(
        //         name: workspaceName(context, workspace!),
        //         label: context.tr(
        //           solo
        //               ? 'more.individual_workspace'
        //               : church
        //               ? 'more.church_workspace'
        //               : alumni
        //               ? 'more.alumni_workspace'
        //               : estate
        //               ? 'more.estate_workspace'
        //               : event
        //               ? 'more.event_workspace'
        //               : committee
        //               ? 'more.committee_workspace'
        //               : club
        //               ? 'more.club_workspace'
        //               : 'more.family_workspace',
        //         ),
        //         color: logoColor,
        //         onSwitch: () => live
        //             ? _switchLiveWorkspace(context, ref)
        //             : showWorkspacePicker(
        //                 context,
        //                 ref,
        //                 state.workspace,
        //                 returnHome: true,
        //               ),
        //       )
        //     else
        //       DesignTile(
        //         title: workspace == null
        //             ? me.workspace
        //             : workspaceName(context, workspace),
        //         subtitle: workspace == null
        //             ? context.tr('more.workspace')
        //             : workspace.kind.label(context),
        //         leading: workspace == null
        //             ? DesignAvatar(
        //                 kitPerson(me.workspace).$1,
        //                 color: DesignColor.teal,
        //               )
        //             : head != null
        //             ? _Logo(workspaceName(context, workspace))
        //             : null,
        //         icon: head != null ? null : workspace?.kind.icon,
        //         trailing: TextButton(
        //           onPressed: () => live
        //               ? _switchLiveWorkspace(context, ref)
        //               : showWorkspacePicker(
        //                   context,
        //                   ref,
        //                   state.workspace,
        //                   returnHome: true,
        //                 ),
        //           child: Text(context.tr('more.switch')),
        //         ),
        //       ),
        //   ],
        // ),
        if (!live || !family || familyRole == FamilyHomeRole.parent)
          WorkspaceTools(
            kind: workspace?.kind ?? WorkspaceKind.business,
            live: live,
          )
        else if (familyRole == FamilyHomeRole.child)
          DesignTile(
            title: context.tr('kid_home.title'),
            icon: TmsIcons.smile,
            onTap: () => TmsRoute.kidHome.open(context),
          ),
        DesignSection(
          children: [
            // Pending and rejected workspaces, and email verification, are on
            // the Account screen; the switcher lists approved ones only.
            if (live)
              DesignTile(
                title: context.tr('more.account_workspaces'),
                subtitle: switch (pendingWorkspaces(ref)) {
                  0 => null,
                  final n => context.plural('more.pending_workspaces', n),
                },
                icon: TmsIcons.person,
                onTap: () => TmsRoute.account.open(context),
              ),
            DesignTile(
              title: context.tr('common.settings'),
              icon: TmsIcons.settings,
              onTap: () => TmsRoute.settings.open(context),
            ),
            DesignTile(
              title: context.tr('common.notifications'),
              icon: TmsIcons.notifications,
              trailing: me.unread > 0 ? TmsChip(label: '${me.unread}') : null,
              onTap: () => TmsRoute.notifications.open(context),
            ),
            DesignTile(
              title: context.tr('common.sign_out'),
              icon: TmsIcons.logout,
              color: DesignColor.rose,
              onTap: () => confirmSignOut(context, ref),
            ),
          ],
        ),
        Center(child: DesignLabel(context.tr('more.sabi_pipu_tms'))),
      ],
    );
  }
}

/// Square workspace logo with initials (`.ws-logo`).
class _Logo extends StatelessWidget {
  // ignore: unused_element_parameter
  const _Logo(this.name, {this.color = DesignColor.teal});
  final String name;
  final Color color;
  @override
  Widget build(BuildContext context) => Container(
    width: 36,
    height: 36,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(11),
    ),
    child: Text(
      name
          .replaceFirst(RegExp(r'^The\s+'), '')
          .split(RegExp(r'\s+'))
          .where((w) => w.isNotEmpty)
          .take(2)
          .map((w) => w[0].toUpperCase())
          .join(),
      style: const TextStyle(
        fontWeight: FontWeight.w800,
        fontSize: 13,
        color: DesignColor.ink,
      ),
    ),
  );
}

/// Family workspace card: logo, "Family workspace" above the name, Switch.
// class _FamilyWorkspaceTile extends StatelessWidget {
//   const _FamilyWorkspaceTile({
//     required this.name,
//     required this.label,
//     required this.color,
//     required this.onSwitch,
//   });
//   final String name, label;
//   final Color color;
//   final VoidCallback onSwitch;
//   @override
//   Widget build(BuildContext context) => InkWell(
//     onTap: onSwitch,
//     child: Padding(
//       padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
//       child: Row(
//         spacing: 12,
//         children: [
//           _Logo(name, color: color),
//           Expanded(
//             child: Column(
//               crossAxisAlignment: CrossAxisAlignment.start,
//               children: [
//                 Text(
//                   label,
//                   style: TextStyle(fontSize: 12, color: context.muted),
//                 ),
//                 Text(
//                   name,
//                   style: const TextStyle(
//                     fontSize: 15,
//                     fontWeight: FontWeight.w600,
//                   ),
//                 ),
//               ],
//             ),
//           ),
//           Text(
//             context.tr('more.switch'),
//             style: TextStyle(
//               fontSize: 13.5,
//               fontWeight: FontWeight.w600,
//               color: context.lavender,
//             ),
//           ),
//         ],
//       ),
//     ),
//   );
// }
