import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_response.dart';
import '../../../router/tms_routes.dart';
import '../../../shared/design/design_tokens.dart';
import '../../../shared/design/design_widgets.dart';
import '../../../shared/design/tms_icons.dart';
import '../../../shared/kit/kit.dart';
import '../../../shared/kit/kit_controls.dart';
import '../../../shared/widgets/tms_chip.dart';
import '../../../shared/widgets/tms_text_field.dart';
import '../../authentication/domain/account.dart';
import '../../tasks/application/tasks_controller.dart';
import '../../tasks/data/tasks_repository.dart';
import '../../tasks/presentation/tasks_screen.dart' show taskErrorMessage;
import '../application/project_detail_controller.dart';
import '../domain/project.dart';
import '../domain/project_plan.dart';
import '../domain/controls_rules.dart';
import '../domain/controls_workflow.dart';
import '../domain/project_controls.dart';
import '../domain/project_rules.dart';
import '../domain/rescue_rules.dart';
import '../../admin/application/admin_controller.dart'
    show canManageWorkspaceProvider;
import 'widgets/project_members.dart';
import 'widgets/project_sheets.dart';

part 'widgets/project_overview.dart';
part 'widgets/project_deliverables.dart';
part 'widgets/project_work.dart';
part 'widgets/project_schedule.dart';
part 'widgets/project_people.dart';
part 'widgets/project_money.dart';
part 'widgets/project_reports.dart';
part 'widgets/project_command.dart';
part 'widgets/project_governance.dart';
part 'widgets/project_risks.dart';
part 'widgets/project_rescue.dart';
part 'widgets/project_helpers.dart';

enum _Tab {
  overview,
  work,
  dates,
  files,
  plan,
  people,
  money,
  reports,
  command,
  delivery,
  resources,
  commercials,
  governance,
  analytics,
}

/// One project: its outcome, deliverables, milestones, work and files.
class ProjectDetailScreen extends ConsumerStatefulWidget {
  const ProjectDetailScreen({super.key});
  @override
  ConsumerState<ProjectDetailScreen> createState() =>
      _ProjectDetailScreenState();
}

class _ProjectDetailScreenState extends ConsumerState<ProjectDetailScreen> {
  _Tab? _tab;

  /// Opens a plan task when it is also a workspace task.
  Future<void> _openTask(PlanTask task) async {
    try {
      final item = await ref.read(tasksRepositoryProvider).byId(task.id);
      if (!mounted) return;
      ref.read(openedTaskProvider.notifier).open(item);
      TmsRoute.task.open(context);
    } catch (_) {
      if (mounted) TmsRoute.tasks.open(context);
    }
  }

  Future<void> _changeMode(ProjectDetail p) async {
    final mode = await designSheet<String>(
      context,
      title: context.tr('project.mode.title'),
      builder: (sheet) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: [
          DesignLabel(context.tr('project.mode.body')),
          DesignSection(
            children: [
              for (final m in const ['Simple', 'Intermediate', 'Advanced'])
                DesignTile(
                  title: context.tr('project.mode.$m'),
                  subtitle: context.tr('project.mode.${m}_hint'),
                  trailing: m == p.mode
                      ? const Icon(TmsIcons.check, color: DesignColor.purple)
                      : null,
                  onTap: () => Navigator.pop(sheet, m),
                ),
            ],
          ),
        ],
      ),
    );
    if (mode == null || mode == p.mode || !mounted) return;
    setState(() => _tab = null);
    await saveProjectChange(
      context,
      ref,
      p,
      (q, now) => q.changeMode(mode, now),
      context.tr('project.mode.changed', namedArgs: {'mode': mode}),
    );
  }

  Future<void> _actions(ProjectDetail p) async {
    final choice = await designSheet<String>(
      context,
      title: context.tr('project.actions'),
      builder: (sheet) => DesignSection(
        children: [
          DesignTile(
            icon: TmsIcons.taskAdd,
            title: context.tr('project.add_task'),
            onTap: () => Navigator.pop(sheet, 'task'),
          ),
          if (p.canManage && !p.closed)
            DesignTile(
              icon: TmsIcons.add,
              color: DesignColor.teal,
              title: context.tr('project.add_deliverable.title'),
              onTap: () => Navigator.pop(sheet, 'deliverable'),
            ),
          if (p.canManage && !p.closed)
            DesignTile(
              icon: TmsIcons.dashboard,
              color: DesignColor.purple,
              title: context.tr('project.mode.title'),
              subtitle: p.mode,
              onTap: () => Navigator.pop(sheet, 'mode'),
            ),
          if (p.canManage)
            DesignTile(
              icon: p.closed ? TmsIcons.undo : TmsIcons.checkCircle,
              color: p.closed ? DesignColor.amber : DesignColor.green,
              title: context.tr(
                p.closed ? 'project.close.reopen' : 'project.close.title',
              ),
              onTap: () => Navigator.pop(sheet, 'close'),
            ),
        ],
      ),
    );
    if (!mounted || choice == null) return;
    switch (choice) {
      case 'task':
        TmsRoute.newTask.open(context);
      case 'deliverable':
        await showAddDeliverableSheet(context, p);
      case 'close':
        await showCloseProjectSheet(context, p);
      case 'mode':
        await _changeMode(p);
    }
  }

  @override
  Widget build(BuildContext context) {
    final opened = ref.watch(openedProjectProvider);
    if (opened == null) {
      return DesignPage(
        title: context.tr('common.projects'),
        children: [
          DesignEmpty(
            context.tr('project.load_failed'),
            context.tr('projects.empty'),
          ),
        ],
      );
    }
    final async = ref.watch(projectDetailProvider(opened.id));
    final p = async.value;
    final health = p == null ? null : healthCheck(p);
    final tabs = _tabsFor(p?.mode ?? 'Simple');
    final tab = tabs.contains(_tab)
        ? _tab!
        : _tabFor(opened.section, tabs) ?? tabs.first;
    return DesignPage(
      title: p?.name ?? opened.name,
      actions: [
        if (p != null)
          KitIconButton(
            icon: TmsIcons.more,
            tooltip: context.tr('project.actions'),
            onPressed: () => _actions(p),
          ),
      ],
      children: [
        if (p == null && !async.hasError)
          const Padding(
            padding: EdgeInsets.all(40),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (p == null) ...[
          DesignEmpty(
            context.tr('project.load_failed'),
            taskErrorMessage(context, async.error),
          ),
          DesignButton(
            context.tr('workspaces.try_again'),
            secondary: true,
            onPressed: () => ref.invalidate(projectDetailProvider(opened.id)),
          ),
        ] else ...[
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              TmsChip(
                label: context.tr('projects.${p.health.code}'),
                color: switch (p.health) {
                  ProjectHealth.offTrack => DesignColor.red,
                  ProjectHealth.atRisk => DesignColor.amber,
                  ProjectHealth.onTrack => DesignColor.green,
                },
                dot: true,
                compact: true,
              ),
              KitTag(p.mode),
              if (p.people[p.acceptOwner] case final owner?)
                TmsChip(
                  label: owner.split(' ').first,
                  compact: true,
                  leading: DesignAvatar(
                    kitPerson(owner).$1,
                    color: kitPerson(owner).$2,
                    size: 20,
                  ),
                ),
            ],
          ),
          if (p.closed)
            _Banner(
              color: DesignColor.green,
              text: context.tr(
                'project.closed_banner',
                namedArgs: {
                  'date': p.closedAt == null
                      ? ''
                      : projectDay(context, p.closedAt!),
                },
              ),
            )
          else if (p.migrated)
            _Banner(
              color: DesignColor.amber,
              text: context.plural(
                'project.migrated',
                p.deliverables
                    .where((d) => d.state == DeliverableState.notRecorded)
                    .length,
              ),
            ),
          if (tabs.length <= 4)
            KitSegment<_Tab>(
              values: tabs,
              selected: tab,
              label: (t) => context.tr('project.tabs.${t.name}'),
              onChanged: (t) => setState(() => _tab = t),
            )
          else
            TmsChipRow(
              padding: 0,
              children: [
                for (final t in tabs)
                  TmsChip(
                    label: context.tr('project.tabs.${t.name}'),
                    selected: t == tab,
                    onTap: () => setState(() => _tab = t),
                  ),
              ],
            ),
          ...switch (tab) {
            _Tab.overview => _overview(context, p, health!),
            _Tab.work => [_Work(project: p, onOpen: _openTask)],
            _Tab.dates => [_Dates(project: p)],
            _Tab.files => [_Files(project: p)],
            _Tab.plan => [_Schedule(project: p)],
            _Tab.delivery => [
              _Work(project: p, onOpen: _openTask),
              _Schedule(project: p),
            ],
            _Tab.people || _Tab.resources => [
              ProjectMembersCard(
                projectId: p.id,
                canManage: p.canManage || ref.watch(canManageWorkspaceProvider),
              ),
              _People(project: p),
            ],
            _Tab.money => [_Money(project: p)],
            _Tab.commercials => [
              _Money(project: p, commercial: true),
              _EarnedValueCard(project: p),
            ],
            _Tab.reports => [_Reports(project: p)],
            _Tab.command => [
              _Command(project: p, onTab: (t) => setState(() => _tab = t)),
            ],
            _Tab.governance => [_Governance(project: p), _Risks(project: p)],
            _Tab.analytics => [
              _Rescue(project: p),
              _EarnedValueCard(project: p),
            ],
          },
        ],
      ],
    );
  }
}

class _Banner extends StatelessWidget {
  const _Banner({required this.color, required this.text});
  final Color color;
  final String text;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: color.withValues(alpha: .12),
      border: Border.all(color: color.withValues(alpha: .35)),
      borderRadius: BorderRadius.circular(16),
    ),
    child: Row(
      spacing: 10,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(TmsIcons.warning, size: 18, color: color),
        Expanded(child: Text(text, style: const TextStyle(height: 1.4))),
      ],
    ),
  );
}
