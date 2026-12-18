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
  shareTarget('/share'),
  notifications('/notifications'),
  attendance('/attendance'),
  reports('/reports'),
  performance('/performance'),
  more('/more'),
  projects('/projects'),
  teams('/teams'),
  team('/teams/detail'),
  files('/files'),
  journal('/journal'),
  birthdays('/birthdays'),
  visitors('/visitors'),
  publicPass('/pass/:code'),
  profile('/profile'),
  settings('/settings'),
  language('/settings/language'),
  profileSettings('/settings/profile'),
  securitySettings('/settings/security'),
  birthdaySettings('/settings/birthday'),
  notificationSettings('/settings/notifications'),
  whatsappSettings('/settings/whatsapp'),
  alertSettings('/settings/sounds'),
  blockedPeople('/settings/blocked'),
  deleteAccount('/settings/delete-account'),
  familyTask('/family/task/new'),
  newFamilyPlan('/family/plans/new'),
  newGig('/gigs/new'),
  collaborators('/collaborators'),
  household('/family/household'),
  kidHome('/family/kid'),
  workspacePlan('/workspace/plan'),
  calendar('/calendar'),
  members('/workspace/members'),
  routines('/workspace/routines'),
  approvalTypes('/workspace/approval-types'),
  workspaceSettings('/workspace/settings'),
  project('/projects/detail'),
  newProject('/projects/new'),
  organogram('/workspace/organogram'),
  frontDesk('/visitors/desk'),
  visitorSetup('/visitors/setup'),
  selfCheckin('/visitors/check-ins');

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
