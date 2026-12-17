import '../../domain/project_health.dart';
import 'project_tabs.dart';
import 'project_ui.dart';

/// Picks another level of detail after showing what changes. Nothing is
/// ever deleted. The level to switch to, or null.
Future<String?> pickProjectMode(BuildContext context, ProjectDetail project) =>
    designSheet<String>(
      context,
      title: context.tr('project.md.title'),
      builder: (_) => _ModePicker(project),
    );

/// What an active control is called, with its value worded.
String controlText(BuildContext context, ActiveControl c) =>
    '${context.tr('project.control.${c.kind.name}')}: '
    '${c.kind == ControlKind.costBaseline ? naira(context, double.tryParse(c.name)) : c.name}';

class _ModePicker extends StatefulWidget {
  const _ModePicker(this.project);
  final ProjectDetail project;

  @override
  State<_ModePicker> createState() => _ModePickerState();
}

class _ModePickerState extends State<_ModePicker> {
  String? _to;

  String _tabs(Iterable<ProjectTab> tabs, String between) =>
      tabs.map((t) => context.tr('project.tab.${t.name}')).join(between);

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: DesignSpace.item,
    children: switch (_to) {
      null => _pick(),
      final to => _preview(to),
    },
  );

  List<Widget> _pick() {
    final now = widget.project.plan.mode;
    return [
      DesignLabel(context.tr('project.md.intro')),
      for (final mode in planModes)
        DesignCard(
          color: mode == now
              ? Color.alphaBlend(
                  DesignColor.purple.withValues(alpha: .14),
                  context.panel,
                )
              : null,
          onTap: () =>
              mode == now ? Navigator.pop(context) : setState(() => _to = mode),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 6,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      modeName(context, mode),
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  if (mode == now)
                    const Icon(TmsIcons.check, color: DesignColor.purple),
                ],
              ),
              Text(context.tr('project.md.pitch.$mode')),
              DesignLabel(_tabs(modeTabs(mode), ' · ')),
            ],
          ),
        ),
    ];
  }

  List<Widget> _preview(String to) {
    final plan = widget.project.plan;
    final more = modeLevel(to) > modeLevel(plan.mode);
    final gained = modeTabs(to).where((t) => !modeTabs(plan.mode).contains(t));
    final copy = plan.clone()
      ..mode = to
      ..log('', 'Mode changed');
    final controls = activeControls(copy);
    return [
      Text(
        '${modeName(context, plan.mode)} → ${modeName(context, to)}',
        style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
      ),
      DesignLabel(context.tr('project.md.preview')),
      ProjectFact(
        context.tr('project.md.views'),
        _tabs(modeTabs(to), ' · '),
        note: gained.isEmpty
            ? null
            : context.tr(
                'project.md.new',
                namedArgs: {'list': _tabs(gained, ', ')},
              ),
      ),
      if (more)
        ProjectFact(
          context.tr('project.md.available'),
          context.tr('project.md.gain.$to'),
          note: context.tr('project.md.empty_fields'),
        )
      else
        ProjectFact(
          context.tr('project.md.controls'),
          controls.isEmpty
              ? context.tr('project.none')
              : [
                  for (final c in controls)
                    '${controlText(context, c)} — '
                        '${context.tr('project.md.stays_active')}',
                ].join('\n'),
        ),
      ProjectFact(
        context.tr('project.md.data'),
        context.tr('project.md.data_kept'),
      ),
      ProjectFact(
        context.tr('project.md.permissions'),
        context.tr('project.md.perm_unchanged'),
      ),
      TmsButton(
        label: context.tr(
          'project.md.switch_to',
          namedArgs: {'mode': modeName(context, to)},
        ),
        onPressed: () => Navigator.pop(context, to),
      ),
      DesignButton(
        context.tr('common.back'),
        secondary: true,
        onPressed: () => setState(() => _to = null),
      ),
    ];
  }
}
