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
import '../../../shared/kit/kit.dart';
import '../../tasks/application/tasks_controller.dart';
import '../../tasks/domain/task.dart';
import '../../tasks/presentation/tasks_screen.dart' show taskErrorMessage;
import '../../tasks/presentation/widgets/task_labels.dart';
import '../../workspace/application/active_workspace_kind.dart';
import '../../workspace/domain/workspace_kind.dart';
import '../../workspace/presentation/widgets/workspace_ui.dart';
import '../application/approvals_controller.dart';

part 'widgets/review_card.dart';
part 'widgets/review_actions.dart';
part 'widgets/review_stats.dart';

class ApprovalsScreen extends ConsumerStatefulWidget {
  const ApprovalsScreen({super.key});
  @override
  ConsumerState<ApprovalsScreen> createState() => _ApprovalsScreenState();
}

class _ApprovalsScreenState extends ConsumerState<ApprovalsScreen> {
  bool newest = false, dragging = false, outgoing = false;
  int person = 0, project = 0;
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
    // Filter choices come from who and what is waiting.
    final people = [
      context.tr('approvals.everyone'),
      ...{for (final t in review.tasks) t.assignee?.name ?? ''},
    ];
    final projects = [
      context.tr('common.all_projects'),
      if (!family) ...{for (final t in review.tasks) taskPlaceText(context, t)},
    ];
    person = person.clamp(0, people.length - 1);
    project = project.clamp(0, projects.length - 1);
    var queue = review.tasks
        .where(
          (t) =>
              (person == 0 || t.assignee?.name == people[person]) &&
              (project == 0 || taskPlaceText(context, t) == projects[project]),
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
                people[person],
                selected: person > 0,
                trailingIcon: TmsIcons.chevronDown,
                onTap: () => _pick(
                  context.tr('approvals.person_title'),
                  people,
                  person,
                  (i) => person = i,
                ),
              ),
              if (!family)
                _ReviewChip(
                  projects[project],
                  selected: project > 0,
                  trailingIcon: TmsIcons.chevronDown,
                  onTap: () => _pick(
                    context.tr('approvals.project_title'),
                    projects,
                    project,
                    (i) => project = i,
                  ),
                ),
            ],
          ),
        ),
        if (task == null) ...[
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
        ] else ...[
          Center(
            child: DesignLabel(
              context.tr('approvals.swipe_right_to_approve_left_to_return'),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: LayoutBuilder(
              builder: (context, bounds) => Stack(
                clipBehavior: Clip.none,
                children: [
                  if (queue.length > 1)
                    Positioned(
                      left: 12,
                      right: 12,
                      bottom: -8,
                      height: 60,
                      child: DesignCard(
                        color: context.raised,
                        child: const SizedBox.shrink(),
                      ),
                    ),
                  GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onHorizontalDragStart: outgoing
                        ? null
                        : (_) => setState(() => dragging = true),
                    onHorizontalDragUpdate: outgoing
                        ? null
                        : (d) => setState(() => dx += d.delta.dx),
                    onHorizontalDragCancel: () {
                      if (!outgoing) {
                        setState(() {
                          dragging = false;
                          dx = 0;
                        });
                      }
                    },
                    onHorizontalDragEnd: outgoing
                        ? null
                        : (_) {
                            if (dx > 102) {
                              _decide(task, true);
                            } else if (dx < -102) {
                              _decide(task, false);
                            } else {
                              setState(() {
                                dragging = false;
                                dx = 0;
                              });
                            }
                          },
                    child: AnimatedSlide(
                      offset: Offset(dx / math.max(bounds.maxWidth, 1), 0),
                      duration: dragging
                          ? Duration.zero
                          : DesignMotion.duration(context, DesignMotion.object),
                      curve: DesignMotion.curve,
                      child: AnimatedRotation(
                        turns: (dx / 2700).clamp(-.095, .095),
                        duration: dragging
                            ? Duration.zero
                            : DesignMotion.duration(
                                context,
                                DesignMotion.object,
                              ),
                        curve: DesignMotion.curve,
                        child: DesignEntrance(
                          key: ValueKey(task.id),
                          child: _ReviewCard(
                            task: task,
                            showPlace: !family,
                            dx: dx,
                            onOpen: () {
                              ref.read(openedTaskProvider.notifier).open(task);
                              TmsRoute.task.open(context);
                            },
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          Row(
            spacing: 10,
            children: [
              Expanded(
                child: DesignButton(
                  context.tr('common.return'),
                  icon: TmsIcons.undo,
                  color: const Color(0xfff59562),
                  onPressed: outgoing ? null : () => _decide(task, false),
                ),
              ),
              Expanded(
                child: DesignButton(
                  context.tr('common.approve'),
                  icon: TmsIcons.check,
                  color: DesignColor.green,
                  onPressed: outgoing ? null : () => _decide(task, true),
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }
}
