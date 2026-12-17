import 'new_project_ui.dart';

/// Where the draft is kept, how complete the set-up is and, once something
/// is kept, deleting it.
class NewProjectStatus extends ConsumerWidget {
  const NewProjectStatus({super.key, required this.onDiscard});
  final VoidCallback onDiscard;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(newProjectProvider);
    final done = state.score == 100;
    final ready = context.tr(
      'project.new.ready',
      namedArgs: {'pct': '${state.score}'},
    );
    return Row(
      spacing: 10,
      children: [
        if (state.saved != DraftSaved.none) ...[
          Tooltip(
            message: context.tr('project.dr.${state.saved.name}'),
            triggerMode: TooltipTriggerMode.tap,
            child: switch (state.saved) {
              DraftSaved.saving => const SizedBox.square(
                dimension: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
              DraftSaved.failed => const Icon(
                TmsIcons.warning,
                size: 20,
                color: DesignColor.red,
              ),
              _ => const Icon(
                TmsIcons.checkCircle,
                size: 20,
                color: DesignColor.green,
              ),
            },
          ),
          KitIconButton(
            icon: TmsIcons.delete,
            tooltip: context.tr('project.dr.discard'),
            onPressed: state.busy ? null : onDiscard,
          ),
        ],
        Tooltip(
          message: ready,
          triggerMode: TooltipTriggerMode.tap,
          child: Semantics(
            label: ready,
            excludeSemantics: true,
            child: SizedBox.square(
              dimension: 40,
              child: Stack(
                fit: StackFit.expand,
                alignment: Alignment.center,
                children: [
                  CircularProgressIndicator(
                    value: state.score / 100,
                    strokeWidth: 4,
                    color: done ? DesignColor.green : DesignColor.purple,
                    backgroundColor: context.raised,
                  ),
                  Center(
                    child: Text(
                      '${state.score}%',
                      style: const TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Five segments that fill as the steps are done. One opens when everything
/// before it is ready.
class NewProjectSteps extends ConsumerWidget {
  const NewProjectSteps({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(newProjectProvider);
    final now = state.step;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 6,
      children: [
        for (final s in ProjectStep.values)
          Expanded(
            child: Semantics(
              button: true,
              enabled: state.canOpen(s),
              selected: s == now,
              child: InkWell(
                onTap: state.canOpen(s)
                    ? () => ref.read(newProjectProvider.notifier).goTo(s)
                    : null,
                borderRadius: BorderRadius.circular(6),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 44),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 6,
                    children: [
                      const SizedBox(height: 4),
                      Container(
                        height: 4,
                        decoration: BoxDecoration(
                          color: s.index <= now.index
                              ? DesignColor.purple
                              : context.raised,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                      Text(
                        context.tr('project.new.step.${s.name}'),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: s == now
                              ? FontWeight.w700
                              : FontWeight.w500,
                          color: s == now ? context.foreground : context.muted,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
