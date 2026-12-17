import '../../domain/project_automations.dart';
import 'project_ui.dart';

/// What each rule does, what it would do now, and what has run. The server
/// runs them.
class ProjectAutomationsTab extends ConsumerStatefulWidget {
  const ProjectAutomationsTab(this.project, {super.key});
  final ProjectDetail project;

  @override
  ConsumerState<ProjectAutomationsTab> createState() =>
      _ProjectAutomationsTabState();
}

class _ProjectAutomationsTabState extends ConsumerState<ProjectAutomationsTab> {
  String? _running;

  Future<void> _run(String rule) async {
    setState(() => _running = rule);
    try {
      final ran = await ref
          .read(projectDetailProvider(widget.project.id).notifier)
          .runAutomation(rule);
      if (!mounted) return;
      designToast(
        context,
        ran > 0
            ? context.plural('project.auto.ran', ran)
            : context.tr('project.auto.nothing_new'),
      );
    } on Object catch (error) {
      if (mounted) projectError(context, error);
    } finally {
      if (mounted) setState(() => _running = null);
    }
  }

  void _switch(String rule, bool on) => saveProject(
    context,
    ref,
    widget.project.id,
    (e) => e.switchAutomation(rule, on, context.tr('project.rule.$rule')),
    done: context.tr(on ? 'project.auto.turned_on' : 'project.auto.turned_off'),
    undo: true,
  );

  void _preview(String rule, List<AutomationEvent> events, Set<String> done) {
    final p = widget.project;
    designSheet<void>(
      context,
      title: context.tr('project.auto.preview'),
      builder: (sheet) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: DesignSpace.item,
        children: [
          Text(
            sheet.tr('project.rule.$rule'),
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          DesignLabel(sheet.tr('project.auto.preview_note')),
          if (events.isEmpty) Text(sheet.tr('project.auto.no_events')),
          for (final e in events)
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 2,
              children: [
                Text(automationText(sheet, e, p.firstName)),
                DesignLabel(
                  [
                    sheet.tr(
                      'project.auto.tells',
                      namedArgs: {'list': e.to.map(p.firstName).join(', ')},
                    ),
                    if (done.contains(e.key)) sheet.tr('project.auto.already'),
                  ].join(' · '),
                ),
              ],
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.project;
    final plan = p.plan;
    final events = automationEvents(
      plan,
      managers: p.managers,
      finance: p.info.withRole('finance'),
      sponsors: p.info.withRole('sponsor'),
    );
    final done = {for (final r in plan.runs) r.key};
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: DesignSpace.item,
      children: [
        DesignLabel(context.tr('project.auto.how')),
        for (final (rule, least) in projectAutomations)
          _RuleCard(
            rule: rule,
            needs: automationAllowed(rule, plan.mode) ? null : least,
            on: plan.automations[rule] == true,
            last: plan.runs.where((r) => r.rule == rule).firstOrNull,
            running: _running == rule,
            onSwitch: p.can.manage ? (on) => _switch(rule, on) : null,
            onPreview: () => _preview(rule, [
              for (final e in events)
                if (e.rule == rule) e,
            ], done),
            onRun:
                !p.can.manage ||
                    _running != null ||
                    !events.any((e) => e.rule == rule && !done.contains(e.key))
                ? null
                : () => _run(rule),
            mayRun: p.can.manage,
          ),
        ProjectCard(
          title: context.tr('project.auto.log'),
          children: [
            if (plan.runs.isEmpty)
              DesignLabel(context.tr('project.auto.no_runs')),
            for (final r in plan.runs.take(20))
              ProjectFact(projectDay(context, parseDay(r.at)), r.result),
          ],
        ),
      ],
    );
  }
}

class _RuleCard extends StatelessWidget {
  const _RuleCard({
    required this.rule,
    required this.needs,
    required this.on,
    required this.last,
    required this.running,
    required this.mayRun,
    required this.onSwitch,
    required this.onPreview,
    required this.onRun,
  });
  final String rule;

  /// The level that offers it, when this one doesn't.
  final String? needs;
  final bool on, running, mayRun;
  final AutomationRun? last;
  final ValueChanged<bool>? onSwitch;
  final VoidCallback onPreview;
  final VoidCallback? onRun;

  @override
  Widget build(BuildContext context) {
    final name = context.tr('project.rule.$rule');
    return Opacity(
      opacity: needs == null ? 1 : .6,
      child: DesignCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 8,
          children: [
            Row(
              spacing: 10,
              children: [
                Expanded(
                  child: Text(name, style: const TextStyle(height: 1.4)),
                ),
                if (needs == null)
                  Semantics(
                    label: name,
                    child: Switch(value: on, onChanged: onSwitch),
                  ),
              ],
            ),
            DesignLabel(
              needs != null
                  ? context.tr(
                      'project.auto.available_in',
                      namedArgs: {'mode': modeName(context, needs!)},
                    )
                  : last == null
                  ? context.tr('project.auto.never_ran')
                  : context.tr(
                      'project.auto.last_ran',
                      namedArgs: {
                        'date': projectDay(context, parseDay(last!.at)),
                      },
                    ),
            ),
            if (needs == null)
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  KitMiniButton(
                    context.tr('project.auto.preview'),
                    onPressed: onPreview,
                  ),
                  if (mayRun)
                    KitMiniButton(
                      context.tr(
                        running
                            ? 'project.auto.running'
                            : 'project.auto.run_now',
                      ),
                      onPressed: onRun,
                    ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}
