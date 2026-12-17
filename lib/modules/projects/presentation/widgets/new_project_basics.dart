import '../../../../shared/widgets/tms_date_box.dart';
import 'new_project_ui.dart';
import 'project_people_fields.dart';

/// The name, the outcome, the dates and who can see it.
class BasicsStep extends ConsumerWidget {
  const BasicsStep({super.key, required this.noun, required this.onNext});

  /// `project`, `plan` or `gig`.
  final String noun;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(newProjectProvider);
    final d = state.draft;
    final n = ref.read(newProjectProvider.notifier);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: DesignSpace.section,
      children: [
        TmsTextField(
          label: context.tr('projects.wizard.name_$noun'),
          hint: context.tr('project.wz.name_ph'),
          initialValue: d.name,
          maxLength: 120,
          onChanged: (v) => n.change((d) => d.copyWith(name: v)),
          onSubmitted: (_) => onNext(),
        ),
        TmsTextField(
          label: context.tr('project.wz.outcome'),
          hint: context.tr('project.wz.outcome_ph'),
          initialValue: d.outcome,
          minLines: 3,
          maxLines: 6,
          onChanged: (v) => n.change((d) => d.copyWith(outcome: v)),
        ),
        TmsFormSection(
          label: context.tr('project.wz.start'),
          helper: d.start.isBefore(today())
              ? context.tr('project.new.past_start')
              : null,
          child: TmsDateBox(
            value: d.start,
            empty: '',
            enabled: true,
            onPicked: (day) => n.change((d) => d.copyWith(start: day)),
          ),
        ),
        TmsFormSection(
          label: context.tr('project.new.due'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: DesignSpace.label,
            children: [
              TmsDateBox(
                value: d.due,
                empty: context.tr('project.no_date'),
                firstDate: d.start,
                enabled: true,
                onPicked: (day) => n.change((d) => d.copyWith(due: () => day)),
                onClear: d.due == null
                    ? null
                    : () => n.change((d) => d.copyWith(due: () => null)),
              ),
              if (state.badDates)
                DesignLabel(
                  context.tr('project.edit.bad_dates'),
                  color: DesignColor.red,
                ),
            ],
          ),
        ),
        VisibilityField(
          confidential: d.confidential,
          onChanged: (v) => n.change((d) => d.copyWith(confidential: v)),
        ),
        TmsFormSection(
          label: context.tr('project.edit.color'),
          child: ColorPick(
            value: d.color,
            onChanged: (c) => n.change((d) => d.copyWith(color: c)),
          ),
        ),
      ],
    );
  }
}

const _icons = {
  'Simple': TmsIcons.checkSquare,
  'Intermediate': TmsIcons.barChart,
  'Advanced': TmsIcons.insights,
};

/// What each level of detail is for and what comes with it.
class LevelStep extends ConsumerWidget {
  const LevelStep({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = ref.watch(newProjectProvider.select((s) => s.draft.mode));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: DesignSpace.item,
      children: [
        for (final mode in planModes)
          Semantics(
            selected: mode == now,
            child: DesignCard(
              color: mode == now
                  ? Color.alphaBlend(
                      DesignColor.purple.withValues(alpha: .16),
                      context.panel,
                    )
                  : null,
              onTap: () => ref
                  .read(newProjectProvider.notifier)
                  .change((d) => d.copyWith(mode: mode)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 8,
                children: [
                  Row(
                    spacing: 10,
                    children: [
                      Icon(_icons[mode], color: DesignColor.purple),
                      Expanded(
                        child: Text(
                          modeName(context, mode),
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      if (mode == now)
                        const Icon(
                          TmsIcons.checkCircleFilled,
                          color: DesignColor.purple,
                        ),
                    ],
                  ),
                  DesignLabel(context.tr('project.new.level.$mode.for')),
                  for (final line in [
                    ...context.tr('project.new.level.$mode.gets').split('\n'),
                    context.plural(
                      'project.new.automations',
                      automationsIn(mode),
                    ),
                  ])
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 8,
                      children: [
                        const Padding(
                          padding: EdgeInsets.only(top: 3),
                          child: Icon(
                            TmsIcons.check,
                            size: 14,
                            color: DesignColor.green,
                          ),
                        ),
                        Expanded(child: Text(line)),
                      ],
                    ),
                  DesignLabel(
                    context.tr(
                      'project.new.roles_are',
                      namedArgs: {
                        'list': [
                          for (final role in projectRolesFor(mode))
                            roleName(context, role),
                        ].join(', '),
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
