import 'dart:math' as math;

import 'package:easy_localization/easy_localization.dart';
import '../../../shared/widgets/tms_chip.dart';
import 'package:material_ui/material_ui.dart';

import '../../../shared/widgets/tms_option_sheet.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../router/dashboard_tabs.dart';
import '../../../router/tms_routes.dart';
import '../../../shared/design/design_tokens.dart';
import '../../../shared/design/design_widgets.dart';
import '../../../shared/design/tms_icons.dart';
import '../../projects/application/project_detail_controller.dart';
import '../../projects/domain/project_reviews.dart';
import '../../tasks/application/tasks_controller.dart';
import '../../tasks/domain/task.dart';
import '../../tasks/presentation/tasks_screen.dart' show taskErrorMessage;
import '../../tasks/presentation/widgets/task_labels.dart';
import '../../workspace/application/active_workspace_kind.dart';
import '../../workspace/domain/workspace_kind.dart';
import '../../workspace/presentation/widgets/workspace_ui.dart';
import '../application/approvals_controller.dart';
import 'widgets/approve_sheet.dart';
import '../../../shared/widgets/tms_avatar.dart';

part 'widgets/review_card.dart';
part 'widgets/review_actions.dart';
part 'widgets/review_deck.dart';
part 'widgets/project_work.dart';
part 'widgets/review_stats.dart';

class ApprovalsScreen extends ConsumerStatefulWidget {
  const ApprovalsScreen({super.key});
  @override
  ConsumerState<ApprovalsScreen> createState() => _ApprovalsScreenState();
}

class _ApprovalsScreenState extends ConsumerState<ApprovalsScreen> {
  bool newest = false, dragging = false, outgoing = false;

  /// Filters by name (null for all), so a decision can't shift them.
  String? person, project;
  double dx = 0;
  void _update(VoidCallback action) => setState(action);

  /// Opens a picker for one of the filter chips' [items].
  Future<void> _pick(
    String title,
    List<String> items,
    int selected,
    void Function(int) apply,
  ) async {
    final pick = await showTmsOptionSheet<int>(
      context,
      title: title,
      selected: selected,
      options: [
        for (final (index, label) in items.indexed)
          (value: index, label: label),
      ],
    );
    if (pick != null && mounted) setState(() => apply(pick));
  }

  @override
  Widget build(BuildContext context) => DashboardTabRefresh(
    onReturn: () {
      if (!ref.read(approvalsProvider).isLoading) {
        ref.invalidate(approvalsProvider);
      }
      ref.invalidate(projectReviewsProvider);
    },
    child: Builder(
      builder: (context) {
        final page = _buildPage(context);
        if (ref.watch(activeWorkspaceKindProvider) != WorkspaceKind.family) {
          return page;
        }
        // Family reaches Approvals from More, so Back returns there instead
        // of leaving the dashboard tabs.
        // The tabs router would otherwise send the system back to Home.
        return BackButtonListener(
          onBackButtonPressed: () async {
            TmsRoute.more.open(context);
            return true;
          },
          child: page,
        );
      },
    ),
  );

  Widget _buildPage(BuildContext context) {
    final async = ref.watch(approvalsProvider);
    final review = async.value;
    // Family has no projects, and opens Approvals from More with its own bar.
    final family =
        ref.watch(activeWorkspaceKindProvider) == WorkspaceKind.family;
    final navigation = family
        ? const WorkspaceNavigation(
            kind: WorkspaceKind.family,
            active: TmsRoute.more,
          )
        : null;
    final tab = family ? null : TmsRoute.approvals;
    final leading = family
        ? DesignIcon(
            icon: TmsIcons.chevronBack,
            label: context.tr('common.back'),
            onPressed: () => TmsRoute.more.open(context),
          )
        : null;
    if (review == null) {
      return DesignPage(
        title: context.tr('approvals.review'),
        tab: tab,
        navigation: navigation,
        leading: leading,
        children: [
          if (async.hasError) ...[
            DesignEmpty(
              context.tr('approvals.load_failed'),
              taskErrorMessage(context, async.error),
            ),
            DesignButton(
              context.tr('workspaces.try_again'),
              secondary: true,
              onPressed: () => ref.invalidate(approvalsProvider),
            ),
          ] else
            const Padding(
              padding: EdgeInsets.all(40),
              child: Center(child: CircularProgressIndicator()),
            ),
        ],
      );
    }
    // Deliverables waiting for review sit above the tasks; Family has none.
    final work = family
        ? const <ProjectReview>[]
        : ref.watch(projectReviewsProvider).value ?? const <ProjectReview>[];
    // Who and what is waiting, plus the current choice once theirs is gone.
    final people = [
      context.tr('approvals.everyone'),
      ...{
        for (final t in review.tasks) t.assignee?.name ?? '',
        for (final r in work) r.from,
        ?person,
      },
    ];
    final projects = [
      context.tr('common.all_projects'),
      if (!family) ...{
        for (final t in review.tasks) taskPlaceText(context, t),
        for (final r in work) r.project,
        ?project,
      },
    ];
    final shownWork = [
      for (final r in work)
        if ((person == null || r.from == person) &&
            (project == null || r.project == project))
          r,
    ];
    var queue = review.tasks
        .where(
          (t) =>
              (person == null || t.assignee?.name == person) &&
              (project == null || taskPlaceText(context, t) == project),
        )
        .toList();
    if (newest) queue = queue.reversed.toList();
    final task = queue.firstOrNull;
    return DesignPage(
      title: context.tr('approvals.review'),
      tab: tab,
      navigation: navigation,
      leading: leading,
      children: [
        _ReviewStats(review: review),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            spacing: 8,
            children: [
              _ReviewChip(
                context.tr(
                  newest ? 'approvals.newest_first' : 'approvals.oldest_first',
                ),
                selected: true,
                trailingIcon: TmsIcons.chevronDown,
                onTap: () async {
                  final pick = await showTmsOptionSheet<bool>(
                    context,
                    title: context.tr('approvals.sort_title'),
                    selected: newest,
                    options: [
                      (
                        value: false,
                        label: context.tr('approvals.oldest_first'),
                      ),
                      (
                        value: true,
                        label: context.tr('approvals.newest_first'),
                      ),
                    ],
                  );
                  if (pick != null && mounted) setState(() => newest = pick);
                },
              ),
              _ReviewChip(
                person ?? people.first,
                selected: person != null,
                trailingIcon: TmsIcons.chevronDown,
                onTap: () => _pick(
                  context.tr('approvals.person_title'),
                  people,
                  person == null ? 0 : people.indexOf(person!),
                  (i) => person = i == 0 ? null : people[i],
                ),
              ),
              if (!family)
                _ReviewChip(
                  project ?? projects.first,
                  selected: project != null,
                  trailingIcon: TmsIcons.chevronDown,
                  onTap: () => _pick(
                    context.tr('approvals.project_title'),
                    projects,
                    project == null ? 0 : projects.indexOf(project!),
                    (i) => project = i == 0 ? null : projects[i],
                  ),
                ),
            ],
          ),
        ),
        if (shownWork.isNotEmpty)
          _ProjectWork(
            shownWork,
            onOpen: (r) {
              ref
                  .read(openedProjectProvider.notifier)
                  .open(r.projectId, r.project, section: ProjectSection.work);
              TmsRoute.project.open(context);
            },
          ),
        if (task == null && shownWork.isEmpty) ...[
          DesignEmpty(
            review.tasks.isEmpty
                ? context.tr('approvals.all_caught_up')
                : context.tr('common.nothing_here'),
            review.tasks.isEmpty
                ? context.tr(
                    'approvals.queue_empty_summary',
                    namedArgs: {
                      'approved': '${review.approved}',
                      'returned': '${review.returned}',
                    },
                  )
                : context.tr('approvals.no_reviews_match_this_filter'),
          ),
          // DesignButton(
          //   context.tr('approvals.back_to_home'),
          //   onPressed: () => TmsRoute.home.open(context),
          // ),
        ] else if (task != null) ...[
          ..._deck(context, task, queue.length, family),
        ],
      ],
    );
  }
}
