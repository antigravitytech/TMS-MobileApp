import '../../domain/project_health.dart';
import 'project_ui.dart';

/// Closing the project with a lesson, or opening it again. Open work needs
/// a written exception, and nothing may be waiting for review.
class ProjectCloseTab extends ConsumerStatefulWidget {
  const ProjectCloseTab(this.project, {super.key, required this.onDone});
  final ProjectDetail project;

  /// Goes back to the first tab.
  final VoidCallback onDone;

  @override
  ConsumerState<ProjectCloseTab> createState() => _ProjectCloseTabState();
}

class _ProjectCloseTabState extends ConsumerState<ProjectCloseTab> {
  final _exception = TextEditingController();
  final _lesson = TextEditingController();
  final _followup = TextEditingController();
  final _why = TextEditingController();
  var _busy = false;

  @override
  void dispose() {
    for (final c in [_exception, _lesson, _followup, _why]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save(void Function(PlanEditor e) change, String done) async {
    if (_busy) return;
    setState(() => _busy = true);
    final saved = await saveProject(
      context,
      ref,
      widget.project.id,
      change,
      done: done,
    );
    if (!mounted) return;
    setState(() => _busy = false);
    if (saved) widget.onDone();
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.project;
    if (!p.can.manage) {
      return DesignCard(child: Text(context.tr('project.close.managers_only')));
    }
    return p.plan.closed ? _reopen(p.plan) : _close(p.plan);
  }

  Widget _reopen(ProjectPlan plan) {
    final ready = _why.text.trim().isNotEmpty;
    final lesson = plan.closeout?.lesson ?? '';
    return ProjectCard(
      title: context.tr('project.reopen_project'),
      spacing: DesignSpace.field,
      children: [
        DesignLabel(
          context.tr(
            'project.close.closed_on',
            namedArgs: {
              'date': projectDay(context, plan.closedAt),
              'lesson': lesson.isEmpty ? '—' : lesson,
            },
          ),
        ),
        TmsTextField(
          label: context.tr('project.close.why_reopen'),
          controller: _why,
          fillColor: context.background,
          onChanged: (_) => setState(() {}),
        ),
        if (!ready) DesignLabel(context.tr('project.close.reason_needed')),
        DesignButton(
          context.tr('project.reopen'),
          busy: _busy,
          onPressed: ready
              ? () => _save(
                  (e) => e.reopen(_why.text),
                  context.tr('project.close.reopened'),
                )
              : null,
        ),
      ],
    );
  }

  Widget _close(ProjectPlan plan) {
    final issues = closeReadiness(plan);
    // A review still waiting can't be closed over an exception: the server
    // refuses it.
    final inReview = [
      for (final d in plan.deliverables)
        if (d.state == DeliverableState.submitted) d.name,
    ];
    final unexplained = issues.isNotEmpty && _exception.text.trim().isEmpty;
    TmsTextField field(
      String key,
      TextEditingController controller, {
      int lines = 1,
    }) => TmsTextField(
      label: context.tr('project.close.$key'),
      hint: context.tr('project.close.${key}_ph'),
      controller: controller,
      minLines: lines == 1 ? null : lines,
      maxLines: lines == 1 ? 1 : 6,
      fillColor: context.background,
      onChanged: (_) => setState(() {}),
    );
    return ProjectCard(
      title: context.tr('project.close_project'),
      spacing: DesignSpace.field,
      children: [
        ProjectNote(
          issues.isEmpty
              ? context.tr('project.close.ready')
              : [for (final r in issues) reasonText(context, r)].join('\n'),
          title: issues.isEmpty
              ? null
              : context.plural('project.close.open', issues.length),
          color: issues.isEmpty ? DesignColor.green : DesignColor.amber,
          icon: issues.isEmpty ? TmsIcons.checkCircle : TmsIcons.warning,
        ),
        if (issues.isNotEmpty) field('exception', _exception, lines: 2),
        field('lesson', _lesson),
        field('followup', _followup),
        if (plan.benefits.isNotEmpty)
          DesignLabel(context.tr('project.close.benefits')),
        for (final name in inReview)
          DesignLabel(
            context.tr('project.close.in_review', namedArgs: {'name': name}),
            color: DesignColor.amber,
          ),
        if (unexplained) DesignLabel(context.tr('project.close.never_auto')),
        DesignButton(
          context.tr('project.close_project'),
          icon: TmsIcons.flag,
          busy: _busy,
          onPressed: inReview.isNotEmpty || unexplained
              ? null
              : () => _save(
                  (e) => e.close(
                    lesson: _lesson.text,
                    followup: _followup.text,
                    exception: issues.isEmpty ? '' : _exception.text,
                  ),
                  issues.isEmpty
                      ? context.tr('project.close.closed')
                      : context.plural(
                          'project.close.closed_open',
                          issues.length,
                        ),
                ),
        ),
        DesignButton(
          context.tr('common.cancel'),
          secondary: true,
          onPressed: widget.onDone,
        ),
      ],
    );
  }
}
