part of 'new_project_customise.dart';

class _Risks extends ConsumerWidget {
  const _Risks({required this.template});
  final ProjectTemplate template;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final n = ref.read(newProjectProvider.notifier);
    final risks = template.risks;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 10,
      children: [
        DesignLabel(context.tr('projects.wizard.risks_hint')),
        for (final (i, r) in risks.indexed)
          DesignCard(
            padding: const EdgeInsets.fromLTRB(12, 12, 4, 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 6,
              children: [
                Expanded(
                  child: Column(
                    spacing: 8,
                    children: [
                      TextFormField(
                        key: ValueKey('risk-$i-${risks.length}'),
                        initialValue: r.title,
                        decoration: _inline(
                          context,
                          context.tr('projects.wizard.risk_ph'),
                        ),
                        onChanged: (v) =>
                            n.updateRisk(i, TemplateRisk(v, risks[i].next)),
                      ),
                      TextFormField(
                        key: ValueKey('next-$i-${risks.length}'),
                        initialValue: r.next,
                        decoration: _inline(
                          context,
                          context.tr('projects.wizard.mitigation_ph'),
                        ),
                        onChanged: (v) =>
                            n.updateRisk(i, TemplateRisk(risks[i].title, v)),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: context.tr('projects.wizard.remove_risk'),
                  onPressed: () => n.removeRisk(i),
                  icon: const Icon(TmsIcons.delete, size: 20),
                ),
              ],
            ),
          ),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: TextButton.icon(
            onPressed: n.addRisk,
            icon: const Icon(TmsIcons.add, size: 18),
            label: Text(context.tr('projects.wizard.add_risk')),
          ),
        ),
      ],
    );
  }
}

class _Automations extends ConsumerWidget {
  const _Automations({required this.template});
  final ProjectTemplate template;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final n = ref.read(newProjectProvider.notifier);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 10,
      children: [
        DesignLabel(context.tr('projects.wizard.auto_hint')),
        DesignSection(
          children: [
            for (final (code, mode) in projectAutomations)
              _AutomationRow(
                code: code,
                mode: mode,
                allowed: automationAllowed(code, template.mode),
                on: template.automations.contains(code),
                onToggle: () => n.toggleAutomation(code),
              ),
          ],
        ),
      ],
    );
  }
}

class _AutomationRow extends StatelessWidget {
  const _AutomationRow({
    required this.code,
    required this.mode,
    required this.allowed,
    required this.on,
    required this.onToggle,
  });
  final String code, mode;
  final bool allowed, on;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final sentence = context.tr(
      'projects.wizard.auto_sentence',
      namedArgs: {
        'when': context.tr('projects.automations.$code.when'),
        'then': context.tr('projects.automations.$code.then'),
      },
    );
    return Opacity(
      opacity: allowed ? 1 : .5,
      child: SwitchListTile.adaptive(
        value: allowed && on,
        activeThumbColor: DesignColor.purple,
        onChanged: allowed ? (_) => onToggle() : null,
        title: Text(sentence, style: const TextStyle(fontSize: 13.5)),
        subtitle: DesignLabel(
          allowed
              ? code
              : '$code · ${context.tr('projects.wizard.available_in', namedArgs: {'mode': context.tr('project.mode.$mode')})}',
        ),
      ),
    );
  }
}
