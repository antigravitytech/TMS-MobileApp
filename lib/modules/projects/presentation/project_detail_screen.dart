import 'package:auto_route/auto_route.dart';

import 'widgets/project_analytics_tab.dart';
import 'widgets/project_automations_tab.dart';
import 'widgets/project_close_tab.dart';
import 'widgets/project_command_tab.dart';
import 'widgets/project_dates_tab.dart';
import 'widgets/project_deliverable_sheet.dart';
import 'widgets/project_files_tab.dart';
import 'widgets/project_governance_tab.dart';
import 'widgets/project_header.dart';
import 'widgets/project_menu.dart';
import 'widgets/project_mode_sheet.dart';
import 'widgets/project_money_tab.dart';
import 'widgets/project_overview_tab.dart';
import 'widgets/project_people_tab.dart';
import 'widgets/project_plan_tab.dart';
import 'widgets/project_reports_tab.dart';
import 'widgets/project_tabs.dart';
import 'widgets/project_task_sheet.dart';
import 'widgets/project_ui.dart';
import 'widgets/project_work_tab.dart';

/// One project and its plan. Its level of detail decides the tabs.
class ProjectDetailScreen extends ConsumerStatefulWidget {
  const ProjectDetailScreen({super.key});

  @override
  ConsumerState<ProjectDetailScreen> createState() =>
      _ProjectDetailScreenState();
}

class _ProjectDetailScreenState extends ConsumerState<ProjectDetailScreen> {
  /// Null for the project's first tab.
  ProjectTab? _tab;

  /// The project a notification or a review opened something on, once its
  /// sheet has been shown.
  OpenedProjectRef? _followed;

  @override
  void initState() {
    super.initState();
    _tab = sectionTab(ref.read(openedProjectProvider)?.section);
  }

  void _setTab(ProjectTab? tab) => setState(() => _tab = tab);

  Future<void> _changeMode(ProjectDetail p) async {
    final to = await pickProjectMode(context, p);
    if (to == null || !mounted) return;
    final saved = await saveProject(
      context,
      ref,
      p.id,
      (e) => e.changeMode(to),
      done: context.tr(
        'project.md.switched',
        namedArgs: {'mode': modeName(context, to)},
      ),
      undo: true,
    );
    if (saved && mounted) _setTab(null);
  }

  /// Opens the deliverable or task the project was opened for, once.
  void _follow(OpenedProjectRef opened, ProjectDetail p) {
    if (_followed == opened) return;
    _followed = opened;
    final deliverable = p.plan.deliverable(opened.deliverable)?.id;
    final task = p.plan.task(opened.task)?.id;
    if (deliverable == null && task == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (deliverable != null) {
        showDeliverable(context, ref, p.id, deliverable);
      } else {
        showPlanTask(context, ref, p.id, task!);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final opened = ref.watch(openedProjectProvider);
    if (opened == null) {
      return DesignPage(
        title: context.tr('common.projects'),
        children: [DesignEmpty(context.tr('project.load_failed'), '')],
      );
    }
    final project = ref.watch(projectDetailProvider(opened.id));
    final p = project.value;
    if (p == null) {
      return DesignPage(
        title: opened.name,
        children: [
          if (project.hasError) ...[
            DesignEmpty(
              context.tr('project.load_failed'),
              projectErrorText(context, project.error!),
              icon: TmsIcons.warning,
            ),
            DesignButton(
              context.tr('workspaces.try_again'),
              secondary: true,
              onPressed: () => ref.invalidate(projectDetailProvider(opened.id)),
            ),
          ] else
            const Padding(
              padding: EdgeInsets.all(40),
              child: Center(child: CircularProgressIndicator()),
            ),
        ],
      );
    }
    _follow(opened, p);
    final tabs = projectTabs(p);
    // The overview stays reachable at the Advanced level, which has no tab
    // for it, as the weekly report does at the Simple one.
    final tab = switch (_tab) {
      null => tabs.first,
      final t
          when tabs.contains(t) ||
              t == ProjectTab.automations ||
              t == ProjectTab.close =>
        t,
      _ => tabs.first,
    };
    return DesignPage(
      title: p.name,
      actions: [
        KitIconButton(
          icon: TmsIcons.more,
          tooltip: context.tr('project.actions'),
          onPressed: () => showProjectMenu(
            context,
            ref,
            p,
            onMode: () => _changeMode(p),
            onTab: _setTab,
            onDeleted: () {
              if (mounted) context.router.maybePop();
            },
          ),
        ),
      ],
      children: [
        ProjectHeader(p, onMode: () => _changeMode(p), onTab: _setTab),
        TmsChipRow(
          padding: 0,
          children: [
            for (final t in [...tabs, if (!tabs.contains(tab)) tab])
              TmsChip(
                label: context.tr('project.tab.${t.name}'),
                selected: t == tab,
                onTap: () => _setTab(t),
              ),
          ],
        ),
        KeyedSubtree(key: ValueKey(tab), child: _body(p, tab)),
      ],
    );
  }

  Widget _body(ProjectDetail p, ProjectTab tab) => switch (tab) {
    ProjectTab.work => ProjectWorkTab(p),
    ProjectTab.overview => ProjectOverviewTab(p, onTab: _setTab),
    ProjectTab.plan => ProjectPlanTab(p),
    ProjectTab.people => ProjectPeopleTab(p),
    ProjectTab.money || ProjectTab.commercials => ProjectMoneyTab(p),
    ProjectTab.dates => ProjectDatesTab(p),
    ProjectTab.files => ProjectFilesTab(p),
    ProjectTab.reports => ProjectReportsTab(p),
    ProjectTab.command => ProjectCommandTab(p, onTab: _setTab),
    ProjectTab.governance => ProjectGovernanceTab(p),
    ProjectTab.analytics => ProjectAnalyticsTab(p),
    ProjectTab.automations => ProjectAutomationsTab(p),
    ProjectTab.close => ProjectCloseTab(p, onDone: () => _setTab(null)),
  };
}
