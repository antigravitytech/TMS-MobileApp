import '../../domain/project_health.dart';
import 'project_health_sheet.dart';
import 'project_mode_sheet.dart';
import 'project_tabs.dart';
import 'project_ui.dart';

/// The outcome, level, health and people above the project's tabs, then
/// what the plan's state means for it.
class ProjectHeader extends ConsumerStatefulWidget {
  const ProjectHeader(
    this.project, {
    super.key,
    required this.onMode,
    required this.onTab,
  });
  final ProjectDetail project;
  final VoidCallback onMode;
  final ValueChanged<ProjectTab> onTab;

  @override
  ConsumerState<ProjectHeader> createState() => _ProjectHeaderState();
}

class _ProjectHeaderState extends ConsumerState<ProjectHeader> {
  var _brief = false;
  var _busy = false;

  Future<void> _publish() async {
    if (_busy) return;
    setState(() => _busy = true);
    await saveProject(
      context,
      ref,
      widget.project.id,
      (e) => e.publish(),
      done: context.tr('project.published'),
    );
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.project;
    final plan = p.plan;
    final health = p.health.overall;
    final work = plan.tasks.any((t) => t.state != PlanTaskState.cancelled);
    final unrecorded = plan.deliverables
        .where((d) => d.state == DeliverableState.notRecorded)
        .length;
    final controls = activeControls(plan);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: DesignSpace.item,
      children: [
        InkWell(
          onTap: () => setState(() => _brief = !_brief),
          borderRadius: BorderRadius.circular(12),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 10,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 5),
                  child: CircleAvatar(
                    radius: 5,
                    backgroundColor: projectColor(p.info.color),
                  ),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 6,
                    children: [
                      Text(
                        plan.outcome.isEmpty
                            ? context.tr('project.no_outcome')
                            : _brief && plan.brief.isNotEmpty
                            ? plan.brief
                            : plan.outcome,
                        maxLines: _brief ? null : 2,
                        overflow: _brief ? null : TextOverflow.ellipsis,
                        style: TextStyle(color: context.muted, height: 1.4),
                      ),
                      if (_brief)
                        DesignLabel(
                          context.tr(
                            'project.brief_meta',
                            namedArgs: {
                              'name': plan.confirmers.map(p.nameOf).join(', '),
                              'date': projectDay(context, plan.start),
                            },
                          ),
                        ),
                    ],
                  ),
                ),
                AnimatedRotation(
                  turns: _brief ? .5 : 0,
                  duration: DesignMotion.duration(context, DesignMotion.fast),
                  child: Icon(
                    TmsIcons.chevronDown,
                    size: 18,
                    color: context.muted,
                    semanticLabel: context.tr('project.show_brief'),
                  ),
                ),
              ],
            ),
          ),
        ),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            StateChip(
              healthName(context, health),
              healthColor(context, health),
              onTap: () => showHealthEvidence(context, p.id),
            ),
            TmsChip(
              label: modeName(context, plan.mode),
              compact: true,
              trailingIcon: p.can.manage ? TmsIcons.chevronDown : null,
              onTap: p.can.manage ? widget.onMode : null,
            ),
            if (p.info.members.isNotEmpty)
              TmsChip(
                label: context.plural(
                  'project.people.title',
                  p.info.members.length,
                ),
                icon: TmsIcons.people,
                compact: true,
                onTap: () => widget.onTab(ProjectTab.people),
              ),
          ],
        ),
        if (plan.draft)
          ProjectNote(
            [
              context.tr('project.draft_banner'),
              if (p.can.manage && !work)
                context.tr('project.publish_needs_work'),
            ].join(' '),
            icon: TmsIcons.edit,
            color: DesignColor.blue,
            actions: [
              if (p.can.manage && work)
                KitMiniButton(
                  context.tr('project.publish_plan'),
                  primary: true,
                  onPressed: _busy ? null : _publish,
                ),
            ],
          ),
        if (plan.closed)
          ProjectNote(
            context.tr(
              'project.closed_banner',
              namedArgs: {'date': projectDay(context, plan.closedAt)},
            ),
            icon: TmsIcons.checkCircle,
            color: DesignColor.green,
            actions: [
              if (p.can.manage)
                KitMiniButton(
                  context.tr('project.reopen'),
                  onPressed: () => widget.onTab(ProjectTab.close),
                ),
            ],
          ),
        if (plan.migrated && unrecorded > 0)
          ProjectNote(
            context.plural('project.migrated_banner', unrecorded),
            icon: TmsIcons.report,
            color: DesignColor.blue,
          ),
        if (controls.isNotEmpty)
          ProjectNote(
            [
              for (final c in controls) controlText(context, c),
              context.tr(
                'project.active_controls_note',
                namedArgs: {'mode': modeName(context, controls.first.from)},
              ),
            ].join('\n'),
            title: context.tr('project.active_controls'),
            icon: TmsIcons.shield,
          ),
      ],
    );
  }
}
