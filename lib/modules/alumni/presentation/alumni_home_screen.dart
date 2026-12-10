import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/environment.dart';
import '../../../router/tms_routes.dart';
import '../../notifications/presentation/widgets/live_notification_bell.dart';
import '../../admin/presentation/widgets/invite_sheet.dart';
import '../../polls/presentation/polls_board.dart';
import '../../specials/presentation/special_home_shell.dart';
import '../../specials/presentation/widgets/special_widgets.dart';
import '../../workspace/domain/local_workspace.dart';
import '../../../shared/kit/kit.dart';
import '../application/alumni_controller.dart';
import 'live_alumni_dues_screen.dart';
import 'widgets/alumni_groups.dart';
import 'widgets/alumni_money.dart';

/// The Class of 2006 home: six tabs on the shared Specials shell.
class AlumniHomeScreen extends ConsumerWidget {
  const AlumniHomeScreen({
    super.key,
    required this.workspace,
    this.initial = AlumniTab.overview,
  });
  final LocalWorkspace workspace;
  final AlumniTab initial;

  @override
  Widget build(BuildContext c, WidgetRef ref) {
    if (ref.watch(environmentProvider).isLive) {
      return LiveAlumniDuesScreen(workspace: workspace, initial: initial);
    }
    final args = (workspace.id, initial);
    final tab = ref.watch(alumniControllerProvider(args));
    final actions = ref.read(alumniControllerProvider(args).notifier);
    final view = ref.watch(alumniViewProvider(workspace.id));
    final year = RegExp(r'\d{4}').firstMatch(workspace.name)?.group(0);
    return SpecialHomeShell<AlumniTab>(
      workspace: workspace,
      logoColor: KitColor.avatar(2),
      logo: year?.substring(2),
      notificationBell: LiveNotificationBell(workspaceId: workspace.id),
      profileAction: const SpecialSearchButton(),
      onIdentityTap: () => TmsRoute.profile.open(c),
      tabs: AlumniTab.values,
      selected: tab,
      label: (t) => c.tr('alumni.tabs.${t.name}'),
      onTab: actions.tab,
      body: view == null
          ? const SizedBox()
          : switch (tab) {
              AlumniTab.overview => AlumniOverview(
                view: view,
                onTab: actions.tab,
              ),
              AlumniTab.dues => AlumniDues(view: view),
              AlumniTab.committees => AlumniCommittees(
                view: view,
                actions: actions,
              ),
              AlumniTab.poll => PollsBoard(
                workspaceId: workspace.id,
                intro: 'alumni.live.poll_intro',
              ),
              AlumniTab.notices => SpecialNotices(
                workspaceId: workspace.id,
                notices: view.notices,
                members: view.size,
              ),
              AlumniTab.directory => AlumniDirectory(
                view: view,
                actions: actions,
                onAdd: () => showInviteSheet(c),
              ),
            },
    );
  }
}
