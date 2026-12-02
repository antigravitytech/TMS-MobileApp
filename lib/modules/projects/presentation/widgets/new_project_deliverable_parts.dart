part of 'new_project_deliverable.dart';

class _MilestoneField extends ConsumerWidget {
  const _MilestoneField({required this.deliverable});
  final TemplateDeliverable deliverable;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final d = deliverable;
    final n = ref.read(newProjectProvider.notifier);
    final on = d.milestone != null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 8,
      children: [
        SwitchListTile.adaptive(
          contentPadding: EdgeInsets.zero,
          value: on,
          activeThumbColor: DesignColor.purple,
          title: Text(
            context.tr('projects.wizard.milestone_toggle'),
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
          ),
          onChanged: (v) => n.updateDeliverable(
            d.key,
            (x) => x.copyWith(
              milestone: () =>
                  v ? context.tr('projects.wizard.milestone_default') : null,
            ),
          ),
        ),
        if (on)
          TmsTextField(
            key: ValueKey('milestone-${d.key}'),
            label: context.tr('projects.wizard.milestone_name'),
            initialValue: d.milestone,
            onChanged: (v) => n.updateDeliverable(
              d.key,
              (x) => x.copyWith(milestone: () => v),
            ),
          ),
      ],
    );
  }
}

class _Tasks extends ConsumerWidget {
  const _Tasks({required this.deliverable, required this.hours});
  final TemplateDeliverable deliverable;
  final bool hours;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final d = deliverable;
    final n = ref.read(newProjectProvider.notifier);
    return TmsFormSection(
      label: context.tr('projects.wizard.tasks'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 8,
        children: [
          for (final (i, task) in d.tasks.indexed)
            Container(
              padding: const EdgeInsets.fromLTRB(12, 6, 4, 8),
              decoration: BoxDecoration(
                color: context.raised,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          key: ValueKey('task-${d.key}-$i-${d.tasks.length}'),
                          initialValue: task.title,
                          onChanged: (v) => n.updateTask(
                            d.key,
                            i,
                            (t) => t.copyWith(title: v),
                          ),
                          style: const TextStyle(fontSize: 14.5),
                          decoration: InputDecoration(
                            isDense: true,
                            border: InputBorder.none,
                            hintText: context.tr('projects.wizard.task_name'),
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: context.tr('projects.wizard.remove_task'),
                        onPressed: () => n.removeTask(d.key, i),
                        icon: Icon(
                          TmsIcons.close,
                          size: 18,
                          color: context.muted,
                        ),
                      ),
                    ],
                  ),
                  Wrap(
                    spacing: 14,
                    runSpacing: 6,
                    children: [
                      _Stepper(
                        label: context.tr('projects.wizard.days'),
                        value: task.duration,
                        min: 1,
                        onChanged: (v) => n.updateTask(
                          d.key,
                          i,
                          (t) => t.copyWith(duration: v),
                        ),
                      ),
                      if (hours)
                        _Stepper(
                          label: context.tr('projects.wizard.hours'),
                          value: task.effort,
                          min: 0,
                          onChanged: (v) => n.updateTask(
                            d.key,
                            i,
                            (t) => t.copyWith(effort: v),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton.icon(
              onPressed: () => n.addTask(d.key),
              icon: const Icon(TmsIcons.add, size: 18),
              label: Text(context.tr('projects.wizard.add_task')),
              style: TextButton.styleFrom(foregroundColor: context.lavender),
            ),
          ),
        ],
      ),
    );
  }
}

class _Stepper extends StatelessWidget {
  const _Stepper({
    required this.label,
    required this.value,
    required this.min,
    required this.onChanged,
  });
  final String label;
  final int value, min;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Text(label, style: TextStyle(color: context.muted, fontSize: 12.5)),
      IconButton(
        visualDensity: VisualDensity.compact,
        tooltip: '−',
        onPressed: value > min ? () => onChanged(value - 1) : null,
        icon: const Icon(TmsIcons.minus, size: 16),
      ),
      Semantics(
        label: label,
        value: '$value',
        child: Text(
          '$value',
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      IconButton(
        visualDensity: VisualDensity.compact,
        tooltip: '+',
        onPressed: () => onChanged(value + 1),
        icon: const Icon(TmsIcons.add, size: 16),
      ),
    ],
  );
}

class _Actions extends ConsumerWidget {
  const _Actions({
    required this.index,
    required this.count,
    required this.deliverable,
    required this.onOpen,
  });
  final int index, count;
  final TemplateDeliverable deliverable;
  final ValueChanged<String> onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final n = ref.read(newProjectProvider.notifier);
    return Row(
      children: [
        IconButton(
          tooltip: context.tr('projects.wizard.up'),
          onPressed: index > 0 ? () => n.moveDeliverable(index, -1) : null,
          icon: const Icon(TmsIcons.chevronUp),
        ),
        IconButton(
          tooltip: context.tr('projects.wizard.down'),
          onPressed: index < count - 1
              ? () => n.moveDeliverable(index, 1)
              : null,
          icon: const Icon(TmsIcons.chevronDown),
        ),
        IconButton(
          tooltip: context.tr('projects.wizard.duplicate'),
          onPressed: () => onOpen(
            n.duplicateDeliverable(
              index,
              (name) => context.tr(
                'projects.wizard.copy_of',
                namedArgs: {'name': name},
              ),
            ),
          ),
          icon: const Icon(TmsIcons.copy),
        ),
        const Spacer(),
        TextButton.icon(
          onPressed: () => n.removeDeliverable(deliverable.key),
          icon: const Icon(TmsIcons.delete, size: 18),
          label: Text(context.tr('projects.wizard.remove_del')),
          style: TextButton.styleFrom(foregroundColor: DesignColor.red),
        ),
      ],
    );
  }
}
