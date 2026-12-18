import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui show TextDirection;

import 'package:auto_route/auto_route.dart';
import 'package:easy_localization/easy_localization.dart';
import '../../projects/presentation/widgets/project_invite_card.dart';
import '../../../shared/widgets/tms_chip.dart';
import '../../authentication/presentation/widgets/sign_out.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/environment.dart';
import '../../../router/dashboard_tabs.dart';
import '../../../router/tms_routes.dart';
import '../../../shared/design/design_tokens.dart';
import '../../../shared/design/design_widgets.dart';
import '../../../shared/design/quick_create.dart';
import '../../../shared/design/tms_icons.dart';
import '../../family/data/family_home_api.dart';
import '../../family/data/kid_home_data.dart';
import '../../family/presentation/live_kid_home.dart';
import '../../approvals/presentation/widgets/approve_sheet.dart';
import '../../tasks/presentation/widgets/task_card.dart';
import '../../tasks/presentation/widgets/task_labels.dart';
import '../../workspace/application/local_workspaces.dart';
import '../../workspace/application/workspace_preview.dart';
import '../../workspace/presentation/workspace_home.dart';

import '../../authentication/application/account_session.dart';
import '../../authentication/domain/account.dart';
import '../../authentication/presentation/account_screen.dart';
import '../../authentication/presentation/awaiting_approval_screen.dart';
import '../../authentication/presentation/widgets/sign_in_loading.dart';
import '../../authentication/presentation/widgets/account_action_form.dart';
import '../../notifications/application/live_notifications.dart';
import '../../notifications/presentation/widgets/live_notification_bell.dart';
import '../../birthdays/domain/birthday.dart';
import '../../tasks/application/tasks_controller.dart';
import '../../tasks/data/tasks_repository.dart' show taskItemFromJson;
import '../application/live_home.dart';
import '../data/live_home_repository.dart';
import 'live_space_dashboard.dart';
import 'widgets/report_log_sheet.dart';

import '../../voice/presentation/voice_command_sheet.dart';

import '../../profile/application/profile_controller.dart';
import '../application/report_week.dart';
import '../../reports/application/reports_controller.dart';
import '../../reports/domain/report.dart' show TeamReport;
import '../../../shared/kit/kit.dart' show kitPerson;
import '../../../shared/widgets/tms_avatar.dart';
import '../../settings/presentation/widgets/my_avatar.dart';

part 'live_home_screen.dart';
part 'widgets/live_business_home.dart';
part 'widgets/live_home_navigation.dart';
part 'widgets/live_dashboard_task.dart';
part 'widgets/home_overview.dart';
part 'widgets/home_cards.dart';
part 'widgets/home_report.dart';
part 'widgets/home_team.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (ref.watch(environmentProvider).isLive) return const LiveHomeScreen();
    final state = ref.watch(workspacePreviewProvider);
    final workspace = ref.watch(localWorkspacesProvider).asData?.value.active;
    if (workspace != null) {
      return WorkspaceHome(
        key: ValueKey(workspace.id),
        workspace: workspace,
        companyName: state.workspace,
      );
    }
    final due = state.tasks
        .where(
          (task) =>
              task.group == 'Mine' &&
              task.due == 'Today' &&
              task.status != 'Completed',
        )
        .toList();
    final reviews = state.reviewQueue.toList();
    final upcoming = state.tasks
        .where((task) => task.id == 'TK-192' && task.status != 'Completed')
        .firstOrNull;
    return Scaffold(
      backgroundColor: context.background,
      bottomNavigationBar: DesignTabs(
        active: TmsRoute.home,
        items: DesignTabs.companyTabs,
      ),
      floatingActionButton: QuickCreate(firstName: state.firstName),
      floatingActionButtonLocation: const _HomeFabLocation(),
      body: SafeArea(
        bottom: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _HomeHeader(state: state),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(
                      20,
                      14,
                      20,
                      DesignSpace.fabClearance,
                    ),
                    children: [
                      DesignEntrance(
                        child: _HomeOverview(
                          firstName: state.firstName,
                          birthday: state.birthdayDismissed
                              ? null
                              : _BirthdayBanner(onClose: state.dismissBirthday),
                          due: due.length,
                          reviews: reviews.length,
                        ),
                      ),
                      const SizedBox(height: DesignSpace.section),
                      _Heading(
                        context.tr('home.daily_report'),
                        trailing: _StatusBadge(
                          context.tr(
                            state.reportSent
                                ? 'home.sent_today'
                                : 'home.due_by_5_00_pm',
                          ),
                          state.reportSent
                              ? DesignColor.green
                              : DesignColor.amber,
                        ),
                      ),
                      const SizedBox(height: 12),
                      _DailyReport(sent: state.reportSent),
                      const SizedBox(height: DesignSpace.section),
                      _Heading(
                        context.tr('home.due_heading'),
                        count: due.length,
                        trailing: _HomeLink(
                          context.tr('home.view_all'),
                          TmsRoute.tasks,
                        ),
                      ),
                      const SizedBox(height: 12),
                      for (final (i, task) in due.indexed) ...[
                        if (i > 0) const SizedBox(height: 10),
                        _DueTask(
                          task: task,
                          open: () => _openTask(context, state, task),
                        ),
                      ],
                      const SizedBox(height: DesignSpace.section),
                      _Heading(
                        context.tr('home.awaiting_heading'),
                        count: reviews.length,
                        trailing: _HomeLink(
                          context.tr('home.open_queue'),
                          TmsRoute.approvals,
                        ),
                      ),
                      const SizedBox(height: 12),
                      AnimatedSize(
                        duration: DesignMotion.duration(
                          context,
                          const Duration(milliseconds: 400),
                        ),
                        curve: DesignMotion.curve,
                        alignment: Alignment.topCenter,
                        child: Column(
                          spacing: 10,
                          children: [
                            if (reviews.isEmpty) const _ReviewClear(),
                            for (final task in reviews)
                              _ReviewCard(
                                key: ValueKey(task.id),
                                task: task,
                                onApprove: () {
                                  state.review(task, approve: true);
                                  designToast(
                                    context,
                                    context.tr(
                                      'approvals.approved_notice',
                                      namedArgs: {'task': task.title},
                                    ),
                                  );
                                },
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: DesignSpace.section),
                      _Heading(
                        context.tr('home.team_today'),
                        trailing: _HomeLink(
                          context.tr('home.summaries'),
                          TmsRoute.reports,
                        ),
                      ),
                      const SizedBox(height: 12),
                      const _TeamSummary.preview(),
                      if (upcoming != null) ...[
                        const SizedBox(height: DesignSpace.section),
                        _Heading(
                          context.tr('home.coming_up'),
                          trailing: _HomeCaption(context.tr('home.next_week')),
                        ),
                        const SizedBox(height: 12),
                        _ComingUp(
                          task: upcoming,
                          open: () => _openTask(context, state, upcoming),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _openTask(
    BuildContext context,
    WorkspacePreview state,
    PreviewTask task,
  ) {
    state.selectTask(task);
    TmsRoute.task.open(context);
  }
}

class _HomeFabLocation extends FloatingActionButtonLocation {
  const _HomeFabLocation();
  @override
  Offset getOffset(ScaffoldPrelayoutGeometry geometry) => Offset(
    geometry.scaffoldSize.width -
        geometry.minInsets.right -
        geometry.floatingActionButtonSize.width -
        18 -
        math.max(0, (geometry.scaffoldSize.width - 560) / 2),
    geometry.contentBottom - geometry.floatingActionButtonSize.height - 16,
  );
}

/// The review queue's empty state, carded like a review so the slot reads
/// as a place where reviews arrive.
class _ReviewClear extends StatelessWidget {
  const _ReviewClear();

  @override
  Widget build(BuildContext context) => DesignCard(
    padding: const EdgeInsets.all(16),
    child: Row(
      spacing: 14,
      children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: DesignColor.green.withValues(alpha: .14),
            shape: BoxShape.circle,
          ),
          child: const Icon(
            TmsIcons.checkCircle,
            color: DesignColor.green,
            size: 20,
          ),
        ),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 2,
            children: [
              Text(
                context.tr('home.review_clear'),
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
              _HomeCaption(context.tr('home.review_clear_description')),
            ],
          ),
        ),
      ],
    ),
  );
}
