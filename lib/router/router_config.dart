import '../modules/visitors/presentation/public_pass_screen.dart';
import 'package:auto_route/auto_route.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/config/environment.dart';
import '../modules/authentication/application/account_session.dart';
import '../modules/authentication/presentation/account_link_screen.dart';
import '../modules/authentication/presentation/oauth_callback_screen.dart';
import '../modules/authentication/presentation/widgets/account_action_form.dart';
import '../modules/admin/presentation/approval_types_screen.dart';
import '../modules/admin/presentation/members_screen.dart';
import '../modules/admin/presentation/organogram_screen.dart';
import '../modules/admin/presentation/routines_screen.dart';
import '../modules/admin/presentation/workspace_settings_screen.dart';
import '../modules/approvals/presentation/approvals_screen.dart';
import '../modules/family_plans/presentation/new_family_plan_screen.dart';
import '../modules/individual/presentation/new_gig_screen.dart';
import '../modules/attendance/presentation/attendance_screen.dart';
import '../modules/authentication/presentation/account_screen.dart';
import '../modules/authentication/presentation/sign_in_screen.dart';
import '../modules/authentication/presentation/welcome_screen.dart';
import '../modules/authentication/presentation/forgot_password_screen.dart';
import '../modules/authentication/presentation/reset_password_screen.dart';
import '../modules/birthdays/presentation/birthdays_screen.dart';
import '../modules/individual/presentation/collaborators_screen.dart';
import '../modules/calendar/presentation/calendar_screen.dart';
import '../modules/chat/presentation/chat_screens.dart';
import '../modules/share/presentation/share_target_screen.dart';
import '../modules/files/presentation/files_screen.dart';
import '../modules/home/presentation/home_screen.dart';
import '../modules/journal/presentation/journal_screen.dart';
import '../modules/notifications/presentation/notifications_screen.dart';
import '../modules/onboarding/presentation/account_screens.dart';
import '../modules/onboarding/presentation/business_ready_screen.dart';
import '../modules/onboarding/presentation/workspace_personalization.dart';
import '../modules/onboarding/presentation/building_screen.dart';
import '../modules/home/data/live_space_projection.dart';
import '../modules/profile/presentation/profile_screen.dart';
import '../modules/projects/presentation/new_project_screen.dart';
import '../modules/projects/presentation/project_detail_screen.dart';
import '../modules/projects/presentation/projects_screen.dart';
import '../modules/reports/presentation/reports_screen.dart';
import '../modules/search/presentation/search_screen.dart';
import '../modules/settings/presentation/alert_settings_screen.dart';
import '../modules/settings/presentation/birthday_settings_screen.dart';
import '../modules/settings/presentation/delete_account_screen.dart';
import '../modules/settings/presentation/blocked_people_screen.dart';
import '../modules/settings/presentation/language_screen.dart';
import '../modules/settings/presentation/notification_settings_screen.dart';
import '../modules/settings/presentation/profile_settings_screen.dart';
import '../modules/settings/presentation/security_settings_screen.dart';
import '../modules/settings/presentation/settings_screen.dart';
import '../modules/tasks/presentation/task_forms.dart';
import '../modules/tasks/presentation/task_detail_screen.dart';
import '../modules/tasks/presentation/tasks_screen.dart';
import '../modules/teams/presentation/team_detail_screen.dart';
import '../modules/teams/presentation/teams_screen.dart';
import '../modules/visitors/presentation/front_desk_screen.dart';
import '../modules/visitors/presentation/self_checkin_screen.dart';
import '../modules/visitors/presentation/visitor_setup_screen.dart';
import '../modules/visitors/presentation/visitors_screen.dart';
import '../modules/workspace/presentation/more_screen.dart';
import '../modules/whatsapp/presentation/whatsapp_settings_screen.dart';
import '../modules/family/presentation/family_task_screen.dart';
import '../modules/family/presentation/household_screen.dart';
import '../modules/family/presentation/kid_home_screen.dart';
import '../modules/workspace/presentation/workspace_plan_screen.dart';
import '../modules/workspace/domain/workspace_kind.dart';
import '../shared/design/design_tokens.dart';
import 'dashboard_tabs.dart';
import 'tms_routes.dart';

final routerConfigProvider = Provider<AppRouter>((ref) {
  final router = AppRouter(
    liveDestination: ref.watch(environmentProvider).isLive
        ? () => ref.read(accountSessionProvider) == null
              ? TmsRoute.splash
              : TmsRoute.account
        : null,
  );
  ref.onDispose(router.dispose);
  return router;
});

class AppRouter extends RootStackRouter {
  AppRouter({this.liveDestination});

  final TmsRoute Function()? liveDestination;
  static const _liveRoutes = {
    TmsRoute.publicPass,
    TmsRoute.splash,
    TmsRoute.welcome,
    TmsRoute.signIn,
    TmsRoute.setup,
    TmsRoute.personalize,
    // "About you" creates a new account, so it opens before sign-in.
    TmsRoute.profileSetup,
    TmsRoute.forgotPassword,
    TmsRoute.resetPassword,
    TmsRoute.verifyEmail,
    TmsRoute.confirmEmailChange,
    TmsRoute.unsubscribe,
    TmsRoute.oauthCallback,
    // The "English" shortcut opens it from any screen, signed in or not.
    TmsRoute.language,
  };

  @override
  List<AutoRouteGuard> get guards => [
    if (liveDestination != null)
      AutoRouteGuard.redirect((resolver) {
        final destination = liveDestination!();
        final allowed =
            _liveRoutes.any((route) => route.name == resolver.routeName) ||
            (destination == TmsRoute.account &&
                {
                  TmsRoute.account.name,
                  dashboardRouteName,
                  TmsRoute.home.name,
                  TmsRoute.kidHome.name,
                  TmsRoute.familyTask.name,
                  TmsRoute.newFamilyPlan.name,
                  TmsRoute.newGig.name,
                  TmsRoute.collaborators.name,
                  TmsRoute.household.name,
                  TmsRoute.notifications.name,
                  TmsRoute.birthdays.name,
                  TmsRoute.calendar.name,
                  TmsRoute.members.name,
                  TmsRoute.routines.name,
                  TmsRoute.approvalTypes.name,
                  TmsRoute.workspaceSettings.name,
                  TmsRoute.project.name,
                  TmsRoute.newProject.name,
                  TmsRoute.organogram.name,
                  TmsRoute.frontDesk.name,
                  TmsRoute.visitorSetup.name,
                  TmsRoute.selfCheckin.name,
                  TmsRoute.chat.name,
                  TmsRoute.conversation.name,
                  TmsRoute.shareTarget.name,
                  TmsRoute.tasks.name,
                  TmsRoute.task.name,
                  TmsRoute.newTask.name,
                  TmsRoute.approvals.name,
                  TmsRoute.projects.name,
                  TmsRoute.teams.name,
                  TmsRoute.team.name,
                  TmsRoute.attendance.name,
                  TmsRoute.reports.name,
                  TmsRoute.performance.name,
                  TmsRoute.files.name,
                  TmsRoute.journal.name,
                  TmsRoute.visitors.name,
                  TmsRoute.profile.name,
                  TmsRoute.settings.name,
                  TmsRoute.language.name,
                  TmsRoute.profileSettings.name,
                  TmsRoute.securitySettings.name,
                  TmsRoute.birthdaySettings.name,
                  TmsRoute.notificationSettings.name,
                  TmsRoute.whatsappSettings.name,
                  TmsRoute.alertSettings.name,
                  TmsRoute.blockedPeople.name,
                  TmsRoute.deleteAccount.name,
                  TmsRoute.search.name,
                  TmsRoute.more.name,
                  TmsRoute.profileSetup.name,
                  TmsRoute.businessReady.name,
                }.contains(resolver.routeName)) ||
            (destination == TmsRoute.account &&
                _dashboardSections.any(
                  (section) =>
                      dashboardSectionRouteName(section.name) ==
                      resolver.routeName,
                )) ||
            (destination == TmsRoute.account &&
                resolver.routeName == TmsRoute.workspacePlan.name &&
                liveWorkspaceSections.values.any(
                  (sections) => sections.any(
                    (s) =>
                        s.name ==
                        resolver.route.queryParams.getString('section', ''),
                  ),
                ));
        return allowed ? null : NamedRoute(destination.name);
      }),
  ];

  static const screens = <TmsRoute, Widget>{
    TmsRoute.splash: SplashScreen(),
    TmsRoute.welcome: WelcomeScreen(),
    TmsRoute.setup: WorkspaceSetupScreen(),
    TmsRoute.building: BuildingScreen(),
    TmsRoute.personalize: WorkspacePersonalization(),
    TmsRoute.signIn: SignInScreen(),
    TmsRoute.account: AccountScreen(),
    TmsRoute.forgotPassword: ForgotPasswordScreen(),
    TmsRoute.resetPassword: ResetPasswordScreen(),
    TmsRoute.verifyEmail: AccountLinkScreen(AccountAction.verify),
    TmsRoute.confirmEmailChange: AccountLinkScreen(
      AccountAction.confirmEmailChange,
    ),
    TmsRoute.unsubscribe: AccountLinkScreen(AccountAction.unsubscribe),
    TmsRoute.oauthCallback: OAuthCallbackScreen(),
    TmsRoute.profileSetup: ProfileSetupScreen(),
    TmsRoute.businessReady: BusinessReadyScreen(),
    TmsRoute.home: HomeScreen(),
    TmsRoute.tasks: TasksScreen(),
    TmsRoute.task: TaskDetailScreen(),
    TmsRoute.newTask: NewTaskScreen(),
    TmsRoute.approvals: ApprovalsScreen(),
    TmsRoute.search: SearchScreen(),
    TmsRoute.chat: ChatScreen(),
    TmsRoute.conversation: ConversationScreen(),
    TmsRoute.shareTarget: ShareTargetScreen(),
    TmsRoute.notifications: NotificationsScreen(),
    TmsRoute.attendance: AttendanceScreen(),
    TmsRoute.reports: ReportsScreen(),
    TmsRoute.performance: PerformanceScreen(),
    TmsRoute.more: MoreScreen(),
    TmsRoute.projects: ProjectsScreen(),
    TmsRoute.teams: TeamsScreen(),
    TmsRoute.team: TeamDetailScreen(),
    TmsRoute.files: FilesScreen(),
    TmsRoute.journal: JournalScreen(),
    TmsRoute.birthdays: BirthdaysScreen(),
    TmsRoute.publicPass: PublicPassScreen(),
    TmsRoute.visitors: VisitorsScreen(),
    TmsRoute.profile: ProfileScreen(),
    TmsRoute.settings: SettingsScreen(),
    TmsRoute.language: LanguageScreen(),
    TmsRoute.profileSettings: ProfileSettingsScreen(),
    TmsRoute.securitySettings: SecuritySettingsScreen(),
    TmsRoute.birthdaySettings: BirthdaySettingsScreen(),
    TmsRoute.notificationSettings: NotificationSettingsScreen(),
    TmsRoute.whatsappSettings: WhatsAppSettingsScreen(),
    TmsRoute.alertSettings: AlertSettingsScreen(),
    TmsRoute.blockedPeople: BlockedPeopleScreen(),
    TmsRoute.deleteAccount: DeleteAccountScreen(),
    TmsRoute.household: HouseholdScreen(),
    TmsRoute.familyTask: FamilyTaskScreen(),
    TmsRoute.newFamilyPlan: NewFamilyPlanScreen(),
    TmsRoute.newGig: NewGigScreen(),
    TmsRoute.collaborators: CollaboratorsScreen(),
    TmsRoute.kidHome: KidHomeScreen(),
    TmsRoute.workspacePlan: WorkspacePlanScreen(),
    TmsRoute.calendar: CalendarScreen(),
    TmsRoute.members: MembersScreen(),
    TmsRoute.routines: RoutinesScreen(),
    TmsRoute.approvalTypes: ApprovalTypesScreen(),
    TmsRoute.workspaceSettings: WorkspaceSettingsScreen(),
    TmsRoute.project: ProjectDetailScreen(),
    TmsRoute.newProject: NewProjectScreen(),
    TmsRoute.organogram: OrganogramScreen(),
    TmsRoute.frontDesk: FrontDeskScreen(),
    TmsRoute.visitorSetup: VisitorSetupScreen(),
    TmsRoute.selfCheckin: SelfCheckinScreen(),
  };

  @override
  RouteType get defaultRouteType => RouteType.custom(
    duration: DesignMotion.page,
    reverseDuration: DesignMotion.fast,
    transitionsBuilder: (context, primary, _, child) {
      if (MediaQuery.disableAnimationsOf(context)) return child;
      final position = Tween(
        begin: const Offset(.04, 0),
        end: Offset.zero,
      ).chain(CurveTween(curve: DesignMotion.curve)).animate(primary);
      final fade = Tween(begin: .65, end: 1.0).animate(primary);
      return FadeTransition(
        opacity: fade,
        child: SlideTransition(position: position, child: child),
      );
    },
  );

  static const _dashboardSections = [
    WorkspaceSection.gigs,
    WorkspaceSection.time,
    WorkspaceSection.invoices,
    WorkspaceSection.chores,
    WorkspaceSection.school,
  ];

  @override
  List<AutoRoute> get routes => [
    for (final route in TmsRoute.values.where((route) => !route.isTab))
      AutoRoute.named(
        route.name,
        (_, data) => route == TmsRoute.calendar
            ? CalendarScreen(meetingId: data.queryParams.optString('meeting'))
            : route == TmsRoute.workspacePlan
            ? WorkspacePlanScreen(params: data.queryParams)
            : route == TmsRoute.newFamilyPlan
            ? NewFamilyPlanScreen(
                workspaceId: data.queryParams.optString('workspace'),
                template: data.queryParams.optString('template'),
              )
            : route == TmsRoute.newGig
            ? NewGigScreen(
                workspaceId: data.queryParams.optString('workspace'),
                template: data.queryParams.optString('template'),
              )
            : route == TmsRoute.search && data.args is String
            ? SearchScreen(initialQuery: data.args as String)
            : screens[route]!,
        type: route == TmsRoute.welcome
            ? RouteType.custom(
                duration: const Duration(milliseconds: 700),
                transitionsBuilder: splashReveal,
              )
            : null,
        path: route.path,
        initial: route == TmsRoute.splash,
        fullMatch: true,
      ),
    AutoRoute.named(
      dashboardRouteName,
      (_, _) => const DashboardTabs(),
      path: '/',
      children: [
        for (final route in TmsRoute.values.where((route) => route.isTab))
          AutoRoute.named(
            route.name,
            (_, _) => DashboardTabPage(child: screens[route]!),
            path: route.path.substring(1),
            fullMatch: true,
          ),
        for (final section in _dashboardSections)
          AutoRoute.named(
            dashboardSectionRouteName(section.name),
            (_, _) => DashboardTabPage(
              child: WorkspacePlanScreen(dashboardSection: section),
            ),
            path: 'workspace/plan/${section.name}',
            fullMatch: true,
          ),
      ],
    ),
  ];
}
