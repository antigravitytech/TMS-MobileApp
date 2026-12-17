import '../../../../shared/widgets/tms_dropdown_field.dart';
import '../../domain/rescue_rules.dart';
import 'project_registers.dart';
import 'project_task_sheet.dart';
import 'project_ui.dart';

part 'project_plan_parts.dart';

/// The schedule against its baseline, what a delay would move, what waits
/// for what, and the risks and changes.
class ProjectPlanTab extends ConsumerWidget {
  const ProjectPlanTab(this.project, {super.key});
  final ProjectDetail project;

  Future<void> _approve(BuildContext context, WidgetRef ref, int next) async {
    final done = context.tr(
      'project.baseline_saved',
      namedArgs: {'v': '$next'},
    );
    final broken = context.tr('project.fix_plan_first');
    await runProject(context, () async {
      final approved = await ref
          .read(projectDetailProvider(project.id).notifier)
          .tryEdit((e) => e.approveBaseline());
      if (context.mounted) designToast(context, approved ? done : broken);
    });
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = project;
    final baseline = p.plan.baseline;
    final next = (baseline?.version ?? 0) + 1;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: DesignSpace.item,
      children: [
        DesignTitle(
          context.tr(
            p.plan.advanced ? 'project.schedule_critical' : 'project.tab.plan',
          ),
        ),
        if (baseline == null)
          DesignLabel(context.tr('project.no_baseline_hint')),
        if (p.schedule.ok)
          _Schedule(p)
        else
          ProjectNote(
            p.schedule.cycle.isEmpty
                ? context.tr('project.unsupported_error')
                : context.tr(
                    'project.cycle_error',
                    namedArgs: {'path': taskPath(p.plan, p.schedule.cycle)},
                  ),
            color: DesignColor.red,
          ),
        if (p.can.manage && !p.plan.closed)
          ProjectAdd(
            context.tr('project.approve_baseline_n', namedArgs: {'v': '$next'}),
            () => _approve(context, ref, next),
            icon: TmsIcons.verified,
          ),
        _Ripple(p),
        _Dependencies(p),
        ProjectRegisters(p),
      ],
    );
  }
}

/// Task names joined in the order they wait for each other.
String taskPath(ProjectPlan plan, List<String> ids) =>
    ids.map((id) => plan.task(id)?.title ?? id).join(' → ');
