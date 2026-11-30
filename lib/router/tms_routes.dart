import 'package:auto_route/auto_route.dart';
import 'package:flutter/widgets.dart';

import 'dashboard_tabs.dart';

enum TmsRoute {
  splash('/'),
  welcome('/welcome'),
  setup('/setup'),
  personalize('/setup/details'),
  building('/setup/building'),
  signIn('/sign-in'),
  account('/account'),
  forgotPassword('/forgot-password'),
  resetPassword('/reset-password'),
  verifyEmail('/verify-email'),
  confirmEmailChange('/confirm-email-change'),
  unsubscribe('/unsubscribe'),
  oauthCallback('/auth/callback'),
  profileSetup('/profile/setup'),
  businessReady('/profile/setup/ready'),
  home('/home'),
  tasks('/tasks'),
  task('/tasks/detail'),
  newTask('/tasks/new'),
  approvals('/approvals'),
  search('/search'),
  chat('/chat'),
  conversation('/chat/conversation'),
  notifications('/notifications'),
  attendance('/attendance'),
  reports('/reports'),
  performance('/performance'),
  more('/more'),
  projects('/projects'),
  teams('/teams'),
  files('/files'),
  journal('/journal'),
  birthdays('/birthdays'),
  visitors('/visitors'),
  profile('/profile'),
  settings('/settings'),
  language('/settings/language'),
  familyTask('/family/task/new'),
  household('/family/household'),
  kidHome('/family/kid'),
  workspacePlan('/workspace/plan');

  const TmsRoute(this.path);
  final String path;

  bool get isTab => const {home, tasks, chat, approvals, more}.contains(this);

  void open(BuildContext context) {
    final router = context.router;
    if (name == router.topRoute.name) return;
    if (isTab) {
      selectDashboardTab(context, name);
      return;
    }
    router.pushPath(path);
  }

  void reset(BuildContext context) => context.router.root.replaceAll([
    NamedRoute(name),
  ], updateExistingRoutes: !isTab);
}
